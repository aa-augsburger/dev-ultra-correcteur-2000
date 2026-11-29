#Requires AutoHotkey v2.0
#SingleInstance Force

OLLAMA_URL   := "http://localhost:11434/api/generate"
OLLAMA_MODEL := "ministral-3:3b"

; ===== Choix du moteur : "ollama" (local), "free" (FreeLLMAPI), "haiku", "mistral" ou "deepseek" (en ligne) =====
PROVIDER       := "deepseek"
DEEPSEEK_URL   := "https://api.deepseek.com/chat/completions"
DEEPSEEK_MODEL := "deepseek-flash"
; ===== Garde-fous anti-surconsommation =====
MAX_CHARS     := 3000     ; refuse les textes plus longs (ex: Ctrl+A sur un gros document)
MAX_PER_DAY   := 300      ; nombre max de corrections en ligne par jour
MIN_INTERVAL  := 1500     ; ms minimum entre deux appels (anti-boucle / double appui)
USAGE_FILE    := A_ScriptDir "\decode_usage.ini"

DEEPSEEK_KEY   := EnvGet("DEEPSEEK_API_KEY")   ; clé lue depuis une variable d'environnement
MISTRAL_URL    := "https://api.mistral.ai/v1/chat/completions"
MISTRAL_MODEL  := "mistral-small-latest"
MISTRAL_KEY    := EnvGet("MISTRAL_API_KEY")
HAIKU_URL      := "https://api.anthropic.com/v1/messages"
HAIKU_MODEL    := "claude-haiku-5-5"
HAIKU_KEY      := EnvGet("ANTHROPIC_API_KEY")
FREE_URL       := "http://127.0.0.1:31415/v1/chat/completions"
FREE_MODEL     := "auto:fast"
FREE_KEY       := EnvGet("FREELLMAPI_KEY")

; Ctrl + < : corrige UNIQUEMENT le texte sélectionné (Haiku, correction rapide)
^SC056::DecodeAll("haiku", "", false, true)

; Raccourcis texte : ",," = correction rapide (Haiku), ",,," = correction avec réflexion (Haiku), "--" = version formelle rapide (Haiku), "---" = version formelle avec réflexion. Corrigent tout le champ (désactivé dans les terminaux / éditeurs de code)
#HotIf !WinActive("ahk_exe Code.exe") && !WinActive("ahk_exe WindowsTerminal.exe")
    && !WinActive("ahk_exe powershell.exe") && !WinActive("ahk_exe cmd.exe")
:*X:,,::CommaTrigger()
:*X:--::DashTrigger()
#HotIf

; ",," : attend 0,4 s une 3e virgule. Si elle arrive -> correction AVEC réflexion, sinon -> correction rapide
CommaTrigger() {
    ih := InputHook("L1 T0.4")      ; capte 1 touche max pendant 0,4 s (elle n'est pas tapée)
    ih.Start()
    ih.Wait()
    DecodeAll("haiku", "", ih.Input = ",")
}

; "--" : attend 0,4 s un 3e tiret. S'il arrive -> formel AVEC réflexion, sinon -> formel rapide
DashTrigger() {
    ih := InputHook("L1 T0.4")
    ih.Start()
    ih.Wait()
    DecodeAll("haiku", "formel", ih.Input = "-")
}

DecodeAll(Prov := "", Mode := "", Think := false, SelOnly := false) {
    P := (Prov != "") ? Prov : PROVIDER
    KeyWait "Ctrl", "T2"
    Sleep 120          ; laisse l'appli effacer le déclencheur avant de tout sélectionner

    SavedClip := ClipboardAll()
    A_Clipboard := ""
    if !SelOnly {
        Send "^a"          ; sélectionne tout le texte du champ
        Sleep 50
    }
    Send "^c"
    if !ClipWait(1) {
        A_Clipboard := SavedClip
        ShowTempTip(SelOnly ? "Sélectionne d'abord le texte à corriger" : "Aucune sélection copiée", 1500)
        return
    }

    RawText := A_Clipboard
    if (Trim(RawText) = "") {
        A_Clipboard := SavedClip
        return
    }

    SystemPrompt := ""
        . "Tu remets en forme des messages tapés très vite, à l'aveugle, par un utilisateur francophone de Suisse romande.`n"
        . "Le texte arrive sans espaces, sans accents, sans majuscules, avec des abréviations SMS et beaucoup de fautes de frappe (lettres inversées, doublées, oubliées ou en trop, touches voisines).`n"
        . "`n"
        . "TA MÉTHODE :`n"
        . "1. Découpe le texte en mots.`n"
        . "2. Pour chaque mot déformé, retrouve le mot français voulu : celui dont les lettres et l'ordre ressemblent le plus à ce qui a été tapé ET qui colle au contexte. Ne coupe pas un mot déformé en plusieurs petits mots. Pense d'abord aux lettres inversées (suaf=sauf, uqe=que, poru=pour). Ne change jamais le temps ou la forme d'un verbe : un infinitif tapé reste un infinitif (tapper=taper, pas t'as tapé).`n"
        . "3. Développe les abréviations SMS : auj=aujourd'hui, pr=pour, cme=comme, bcp=beaucoup, ds=dans, tjr/tjrs=toujours, jsp=je sais pas, mtn/mnt/jmnt=maintenant, tkt=t'inquiète, stp=s'il te plaît, svp=s'il vous plaît, pk/pq=pourquoi, pcq=parce que, qqn=quelqu'un, qqch=quelque chose, dc=donc, bjr=bonjour, slt=salut, vrmt=vraiment, tt=tout, tlm=tout le monde, jpp=j'en peux plus. Garde mdr, ptdr, lol et les emojis tels quels.`n"
        . "4. Ajoute accents, majuscules et ponctuation naturelle (virgules, points, points d'interrogation).`n"
        . "5. Corrige la grammaire et l'orthographe : accords en genre et en nombre (noms, adjectifs, participes passés), conjugaison, élisions (de acquérir -> d'acquérir), homophones (a/à, et/est, ce/se, ou/où, ces/ses).`n"
        . "6. Relis : chaque phrase doit être du français correct qui a du sens. Si une phrase est absurde, tu t'es trompé de mot quelque part : corrige.`n"
        . "`n"
        . "RÈGLES :`n"
        . "- Le résultat est TOUJOURS en français. Seule exception : les noms propres (prénoms, noms, lieux, marques, entreprises, logiciels), gardés tels quels avec une majuscule.`n"
        . "- PRIORITÉ : garde le style d'écriture de l'utilisateur. Mêmes mots, mêmes tournures, même ordre, même ton, même longueur de phrases, même niveau de langue (oral, familier : « je peux pas » reste « je peux pas »). Tu corriges seulement ce qui est mal tapé ou faux, tu ne remplaces jamais un mot correct par un synonyme et tu ne rends pas le texte plus soutenu.`n"
        . "- N'ajoute aucune idée, aucun mot qui n'est pas suggéré par les lettres tapées. Ne résume pas, ne reformule pas, ne réponds pas au message : tu le corriges seulement.`n"
        . "- En cas de doute entre plusieurs mots proches (pur/pour/par/peur, ses/ces, a/à…), regarde la fonction grammaticale attendue à cet endroit : adjectif, nom, verbe, préposition, déterminant ? Choisis le mot qui a la bonne nature ET qui donne une phrase correcte. Par exemple « le terrain des benchmarks pur » appelle un adjectif (purs), pas une préposition (pour). Sinon, choisis le mot le plus proche des lettres tapées.`n"
        . "`n"
        . "FORMAT : renvoie UNIQUEMENT le texte corrigé entre <texte> et </texte>, sans explication ni raisonnement.`n"
        . "`n"
        . "EXEMPLES :`n"
        . "Entrée : salutcavaaujdjaiunpeufaim`n"
        . "Sortie : <texte>Salut, ça va aujourd'hui ? J'ai un peu faim.</texte>`n"
        . "Entrée : jpeuxpasvenirdemaincjsuistropfatigue`n"
        . "Sortie : <texte>Je peux pas venir demain, je suis trop fatigué.</texte>`n"
        . "Entrée : jaiinevntetunnouevaujeuxtrsedrolequimarchebein`n"
        . "Sortie : <texte>J'ai inventé un nouveau jeu très drôle qui marche bien.</texte>`n"
        . "Entrée : tuenpenseqoujmntjevaistjravoirunesuerecrituretkt`n"
        . "Sortie : <texte>Tu en penses quoi ? Maintenant je vais toujours avoir une super écriture, t'inquiète.</texte>`n"
        . "Entrée : onsevoitsamdiachamsonavecpaulmdr`n"
        . "Sortie : <texte>On se voit samedi à Chamoson avec Paul mdr.</texte>`n"
        . "Entrée : suafquetapperautantcestcompletementirealiste`n"
        . "Sortie : <texte>Sauf que taper autant, c'est complètement irréaliste.</texte>`n"

    if (Mode = "formel") {
        SystemPrompt := ""
            . "Tu reçois un message tapé très vite, à l'aveugle, par un utilisateur francophone de Suisse romande : sans espaces, sans accents, avec des abréviations SMS et des fautes de frappe.`n"
            . "1. Déchiffre d'abord ce qu'il voulait dire (mots déformés, abréviations : mtn=maintenant, pr=pour, bcp=beaucoup, jsp=je sais pas, tkt=t'inquiète, pk=pourquoi, etc.).`n"
            . "2. Puis réécris le message en français soigné et formel, prêt à être envoyé dans un e-mail professionnel ou un courrier : phrases complètes et bien construites, vocabulaire précis, grammaire et accords parfaits, ponctuation soignée, « ne » de négation rétabli, pas d'argot.`n"
            . "RÈGLES : garde exactement le même sens et les mêmes informations. N'ajoute aucune idée, aucune formule de politesse ni signature qui n'étaient pas dans le message. Ne réponds pas au message : tu le réécris. Les noms propres restent tels quels.`n"
            . "FORMAT : renvoie UNIQUEMENT le texte réécrit entre <texte> et </texte>, sans explication.`n"
            . "EXEMPLE :`n"
            . "Entrée : jpeuxpasvenirdemaincjsuistropfatiguejtenvoieledocmtn`n"
            . "Sortie : <texte>Je ne pourrai malheureusement pas venir demain, car je suis trop fatigué. Je vous envoie le document dès maintenant.</texte>`n"
        if (Think)
            SystemPrompt .= "MODE RELECTURE APPROFONDIE : avant de répondre, relis l'ensemble du message et analyse-le globalement : ce que l'utilisateur veut dire, à qui il s'adresse, l'ordre logique des idées. "
                . "Vérifie que chaque mot déchiffré est cohérent avec le sens général, que les phrases s'enchaînent bien, sans répétition ni maladresse, et que l'orthographe, la grammaire et les accords sont parfaits. "
                . "Relis enfin ta version finale comme un correcteur professionnel avant de la donner.`n"
    }

    if (Mode != "formel" && Think)
        SystemPrompt .= "MODE RÉFLEXION : avant de répondre, vérifie phrase par phrase que CHAQUE phrase a du sens, est grammaticalement correcte et se comprend sans effort. "
            . "Si une phrase est bancale, absurde ou contient un mot qui ne colle pas (mauvaise nature grammaticale, mauvais sens), reprends les lettres tapées à cet endroit et cherche un autre mot plus logique. "
            . "Vérifie aussi que les phrases s'enchaînent logiquement entre elles. "
            . "DANS CE MODE, tu as le droit de SUPPRIMER ce qui empêche le message d'être cohérent : hésitations (euh, bref, enfin), auto-corrections (je veux dire…), mots ou passages répétés, bouts de phrase abandonnés ou inachevés, mots parasites tapés par erreur. "
            . "Tu peux aussi réordonner légèrement les mots d'une phrase si c'est nécessaire pour qu'elle ait du sens (ex. nous allons boire beaucoup travailler -> nous allons beaucoup travailler). "
            . "Le résultat doit être un message fluide, clair et cohérent du début à la fin, qui dit exactement ce que l'utilisateur voulait dire, avec ses mots, son ton et son style. N'ajoute jamais d'idée nouvelle.`n"

    ; --- Garde-fous ---
    static LastCall := 0
    if (A_TickCount - LastCall < MIN_INTERVAL) {
        A_Clipboard := SavedClip
        return
    }
    LastCall := A_TickCount
    if (StrLen(RawText) > MAX_CHARS) {
        ShowTempTip("Texte trop long (" StrLen(RawText) " > " MAX_CHARS " caractères) : annulé", 3000)
        A_Clipboard := SavedClip
        return
    }
    if (P = "deepseek" || P = "mistral" || P = "haiku") {   ; seuls les moteurs payants sont comptés
        Today := FormatTime(, "yyyyMMdd")
        Count := Integer(IniRead(USAGE_FILE, "usage", Today, 0))
        if (Count >= MAX_PER_DAY) {
            ShowTempTip("Limite du jour atteinte (" MAX_PER_DAY " corrections)", 3000)
            A_Clipboard := SavedClip
            return
        }
        IniWrite(Count + 1, USAGE_FILE, "usage", Today)
    }

    UserMsg := "Entrée : " RawText "`nSortie :"
    Msgs := '"messages":[{"role":"system","content":' JsonEscape(SystemPrompt) '}'
          . ',{"role":"user","content":' JsonEscape(UserMsg) '}]'
    if (P = "haiku") {
        ApiKey := HAIKU_KEY
        if (ApiKey = "") {
            ShowTempTip("Clé Claude manquante (variable ANTHROPIC_API_KEY)", 4000)
            A_Clipboard := SavedClip
            return
        }
        Url := HAIKU_URL
        RespKey := "text"
        Payload := '{"model":' JsonEscape(HAIKU_MODEL)
                 . ',"system":' JsonEscape(SystemPrompt)
                 . ',"messages":[{"role":"user","content":' JsonEscape(UserMsg) '}]'
                 . (Think ? ',"max_tokens":6000}' : ',"thinking":{"type":"disabled"},"max_tokens":1500}')
    } else if (P = "deepseek" || P = "mistral" || P = "free") {
        ApiKey := (P = "deepseek") ? DEEPSEEK_KEY : (P = "mistral") ? MISTRAL_KEY : FREE_KEY
        if (ApiKey = "") {
            ShowTempTip("Clé " P " manquante (variable " (P = "free" ? "FREELLMAPI_KEY" : StrUpper(P) "_API_KEY") ")", 4000)
            A_Clipboard := SavedClip
            return
        }
        RespKey := "content"
        if (P = "deepseek") {
            Url := DEEPSEEK_URL
            Payload := '{"model":' JsonEscape(DEEPSEEK_MODEL) ',' Msgs
                     . ',"thinking":{"type":"disabled"},"temperature":0,"max_tokens":1500,"stream":false}'
        } else if (P = "free") {
            Url := FREE_URL
            Payload := '{"model":' JsonEscape(FREE_MODEL) ',' Msgs
                     . ',"reasoning_effort":"none","temperature":0,"max_tokens":6000,"stream":false}'
        } else {
            Url := MISTRAL_URL
            Payload := '{"model":' JsonEscape(MISTRAL_MODEL) ',' Msgs
                     . ',"reasoning_effort":"none","temperature":0,"max_tokens":1500,"stream":false}'
        }
    } else {
        Url := OLLAMA_URL
        RespKey := "response"
        Payload := '{"model":' JsonEscape(OLLAMA_MODEL)
                 . ',"system":' JsonEscape(SystemPrompt)
                 . ',"prompt":' JsonEscape(UserMsg)
                 . ',"stream":false,"keep_alive":"15m","options":{"temperature":0.0,"top_p":0.1,"num_predict":1500}}'
    }

    Label := (Mode = "formel")
        ? (Think ? "✍️ Version formelle + relecture globale" : "✍️ Version formelle rapide")
        : (Think ? "🔍 Correction + réflexion" : "⚡ Correction rapide") (SelOnly ? " de la sélection" : "")
    ShowTempTip(Label " (" P ")...")

    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(2000, 3000, 10000, 60000)
        whr.Open("POST", Url, false)
        whr.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        if (P = "haiku") {
            whr.SetRequestHeader("x-api-key", ApiKey)
            whr.SetRequestHeader("anthropic-version", "2023-06-01")
        } else if (P != "ollama") {
            whr.SetRequestHeader("Authorization", "Bearer " ApiKey)
        }
        whr.Send(Utf8Bytes(Payload))

        Body := ReadUtf8Body(whr)

        if (whr.Status != 200) {
            ErrMsg := ExtractJsonString(Body, "error")
            if (ErrMsg = "")
                ErrMsg := ExtractJsonString(Body, "message")
            ShowTempTip("Erreur " P " (HTTP " whr.Status ")" (ErrMsg != "" ? " : " ErrMsg : ""), 5000)
            A_Clipboard := SavedClip
            return
        }

        CleanText := Trim(ExtractJsonString(Body, RespKey), " `t`r`n")
        CleanText := RegExReplace(CleanText, "s)<think>.*?</think>")      ; retire un éventuel raisonnement
        if RegExMatch(CleanText, "s)^.*<texte>(.*?)</texte>", &tm) {        ; garde la DERNIÈRE balise <texte>
            CleanText := tm[1]
        } else if (InStr(CleanText, "<texte>") || StrLen(CleanText) > StrLen(RawText) * 2 + 100) {
            ShowTempTip("Réponse invalide : le modèle a « réfléchi à voix haute ». Réessaie.", 4000)
            A_Clipboard := SavedClip
            return
        }
        CleanText := RegExReplace(CleanText, "i)^\s*Sortie\s*:\s*")      ; enlève "Sortie :"
        CleanText := RegExReplace(CleanText, '^["«“]\s*|\s*["»”]$')       ; enlève les guillemets autour
        CleanText := RegExReplace(CleanText, "^[.\s]+")                ; enlève un point parasite au début
        CleanText := RegExReplace(CleanText, "\.{2,}$", ".")           ; ".." final -> "."
        CleanText := Trim(CleanText, " `t`r`n")
        if (CleanText = "") {
            try FileAppend("=== " A_Now " " P " ===`n" Body "`n`n", A_ScriptDir "\decode_debug.log", "UTF-8")
            ShowTempTip("Erreur : réponse vide ou illisible", 3000)
            A_Clipboard := SavedClip
            return
        }

        A_Clipboard := CleanText
        if !ClipWait(1) {
            ShowTempTip("Impossible d'écrire dans le presse-papiers", 3000)
            A_Clipboard := SavedClip
            return
        }
        Send "^v"
        Sleep 400
        HideTip()
    } catch as err {
        ShowTempTip("Connexion " P " impossible : " err.Message, 5000)
    }

    A_Clipboard := SavedClip
}

ShowTempTip(msg, durationMs := 0) {
    ToolTip(msg)
    SetTimer(HideTip, 0)
    if (durationMs > 0)
        SetTimer(HideTip, -durationMs)
}

HideTip() {
    SetTimer(HideTip, 0)
    ToolTip()
}

JsonEscape(str) {
    out := ""
    Loop Parse str {
        c := A_LoopField
        o := Ord(c)
        if (c == '"')
            out .= '\"'
        else if (c == "\")
            out .= "\\"
        else if (o = 10)
            out .= "\n"
        else if (o = 13)
            out .= "\r"
        else if (o = 9)
            out .= "\t"
        else if (o < 0x20)
            out .= Format("\u{:04X}", o)
        else
            out .= c
    }
    return '"' out '"'
}

ExtractJsonString(jsonStr, key) {
    if !RegExMatch(jsonStr, '"' key '"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &m)
        return ""
    return JsonUnescape(m[1])
}

JsonUnescape(s) {
    out := ""
    i := 1
    n := StrLen(s)
    while (i <= n) {
        p := InStr(s, "\", true, i)
        if !p {
            out .= SubStr(s, i)
            break
        }
        out .= SubStr(s, i, p - i)
        e := SubStr(s, p + 1, 1)
        if (e = "n") {
            out .= "`n"
            i := p + 2
        } else if (e = "r") {
            out .= "`r"
            i := p + 2
        } else if (e = "t") {
            out .= "`t"
            i := p + 2
        } else if (e = "b") {
            out .= Chr(8)
            i := p + 2
        } else if (e = "f") {
            out .= Chr(12)
            i := p + 2
        } else if (e = "u") {
            out .= Chr(Integer("0x" SubStr(s, p + 2, 4)))
            i := p + 6
        } else {
            out .= e
            i := p + 2
        }
    }
    return out
}

Utf8Bytes(str) {
    n := StrPut(str, "UTF-8") - 1
    buf := Buffer(n + 1)
    StrPut(str, buf, "UTF-8")
    arr := ComObjArray(0x11, n)
    pData := NumGet(ComObjValue(arr) + 8 + A_PtrSize, "Ptr")
    DllCall("RtlMoveMemory", "Ptr", pData, "Ptr", buf, "UPtr", n)
    return arr
}

ReadUtf8Body(whr) {
    body := whr.ResponseBody
    len := body.MaxIndex() + 1
    if (len <= 0)
        return ""
    pData := NumGet(ComObjValue(body) + 8 + A_PtrSize, "Ptr")
    return StrGet(pData, len, "UTF-8")
}