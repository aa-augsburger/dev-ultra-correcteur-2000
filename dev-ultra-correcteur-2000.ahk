#Requires AutoHotkey v2.0
#SingleInstance Force

OLLAMA_URL   := "http://localhost:11434/api/generate"
OLLAMA_MODEL := "ministral-3:3b"

; ===== Choix du moteur : "ollama" (local), "free" (FreeLLMAPI), "haiku", "mistral" ou "deepseek" (en ligne) =====
PROVIDER       := "haiku"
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

; Raccourci : Ctrl + <  (touche à gauche du Y sur clavier suisse)
^SC056::DecodeAll()

; Raccourci texte : taper ",," corrige tout le champ (désactivé dans les terminaux / éditeurs de code)
#HotIf !WinActive("ahk_exe Code.exe") && !WinActive("ahk_exe WindowsTerminal.exe")
    && !WinActive("ahk_exe powershell.exe") && !WinActive("ahk_exe cmd.exe")
:*X:,,::DecodeAll()
#HotIf

DecodeAll() {
    KeyWait "Ctrl", "T2"
    Sleep 120          ; laisse l'appli effacer les ",," avant de tout sélectionner

    SavedClip := ClipboardAll()
    A_Clipboard := ""
    Send "^a"          ; sélectionne tout le texte du champ
    Sleep 50
    Send "^c"
    if !ClipWait(1) {
        A_Clipboard := SavedClip
        ShowTempTip("Aucune sélection copiée", 1500)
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
        . "2. Pour chaque mot déformé, retrouve le mot français voulu : celui dont les lettres et l'ordre ressemblent le plus à ce qui a été tapé ET qui colle au contexte. Ne coupe pas un mot déformé en plusieurs petits mots.`n"
        . "3. Développe les abréviations SMS : auj=aujourd'hui, pr=pour, cme=comme, bcp=beaucoup, ds=dans, tjr/tjrs=toujours, jsp=je sais pas, mtn/mnt/jmnt=maintenant, tkt=t'inquiète, stp=s'il te plaît, svp=s'il vous plaît, pk/pq=pourquoi, pcq=parce que, qqn=quelqu'un, qqch=quelque chose, dc=donc, bjr=bonjour, slt=salut, vrmt=vraiment, tt=tout, tlm=tout le monde, jpp=j'en peux plus. Garde mdr, ptdr, lol et les emojis tels quels.`n"
        . "4. Ajoute accents, majuscules et ponctuation naturelle (virgules, points, points d'interrogation).`n"
        . "5. Relis : chaque phrase doit être du français correct qui a du sens. Si une phrase est absurde, tu t'es trompé de mot quelque part : corrige.`n"
        . "`n"
        . "RÈGLES :`n"
        . "- Le résultat est TOUJOURS en français. Seule exception : les noms propres (prénoms, noms, lieux, marques, entreprises, logiciels), gardés tels quels avec une majuscule.`n"
        . "- Garde le style et le niveau de langue de l'utilisateur (oral, familier, « je peux pas » reste « je peux pas »). Ne rends pas le texte plus soutenu.`n"
        . "- N'ajoute aucune idée, aucun mot qui n'est pas suggéré par les lettres tapées. Ne résume pas, ne reformule pas, ne réponds pas au message : tu le corriges seulement.`n"
        . "- En cas de doute, choisis le mot le plus courant et le plus proche des lettres tapées.`n"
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
    if (PROVIDER = "deepseek" || PROVIDER = "mistral" || PROVIDER = "haiku") {   ; seuls les moteurs payants sont comptés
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
    if (PROVIDER = "haiku") {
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
                 . ',"thinking":{"type":"disabled"},"max_tokens":1500}'
    } else if (PROVIDER = "deepseek" || PROVIDER = "mistral" || PROVIDER = "free") {
        ApiKey := (PROVIDER = "deepseek") ? DEEPSEEK_KEY : (PROVIDER = "mistral") ? MISTRAL_KEY : FREE_KEY
        if (ApiKey = "") {
            ShowTempTip("Clé " PROVIDER " manquante (variable " (PROVIDER = "free" ? "FREELLMAPI_KEY" : StrUpper(PROVIDER) "_API_KEY") ")", 4000)
            A_Clipboard := SavedClip
            return
        }
        RespKey := "content"
        if (PROVIDER = "deepseek") {
            Url := DEEPSEEK_URL
            Payload := '{"model":' JsonEscape(DEEPSEEK_MODEL) ',' Msgs
                     . ',"thinking":{"type":"disabled"},"temperature":0,"max_tokens":1500,"stream":false}'
        } else if (PROVIDER = "free") {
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

    ShowTempTip("Décodage (" PROVIDER ")...")

    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(2000, 3000, 10000, 60000)
        whr.Open("POST", Url, false)
        whr.SetRequestHeader("Content-Type", "application/json; charset=utf-8")
        if (PROVIDER = "haiku") {
            whr.SetRequestHeader("x-api-key", ApiKey)
            whr.SetRequestHeader("anthropic-version", "2023-06-01")
        } else if (PROVIDER != "ollama") {
            whr.SetRequestHeader("Authorization", "Bearer " ApiKey)
        }
        whr.Send(Utf8Bytes(Payload))

        Body := ReadUtf8Body(whr)

        if (whr.Status != 200) {
            ErrMsg := ExtractJsonString(Body, "error")
            if (ErrMsg = "")
                ErrMsg := ExtractJsonString(Body, "message")
            ShowTempTip("Erreur " PROVIDER " (HTTP " whr.Status ")" (ErrMsg != "" ? " : " ErrMsg : ""), 5000)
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
            try FileAppend("=== " A_Now " " PROVIDER " ===`n" Body "`n`n", A_ScriptDir "\decode_debug.log", "UTF-8")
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
        ShowTempTip("Connexion " PROVIDER " impossible : " err.Message, 5000)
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