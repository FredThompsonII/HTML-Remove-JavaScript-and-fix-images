@echo off
REM HTML - Remove JavaScript and fix images.bat
REM (c) Fred Thompson
REM
REM Purpose:      Cleans SingleFile-saved .htm and .html pages and splits them into their component files.
REM               Passes, in order: custom rules, JavaScript removal, meta tags except the charset, embedded
REM               files (images, fonts, SVG) to [name]_files, web font downloads, web links pointed at local
REM               copies, videos, style blocks merged into [name]_files\style.css, .js files deleted from
REM               [name]_files, pretty-print at 3 spaces per level, empty lines removed.
REM Videos:       On any page, each embedded video becomes a plain player pointing at its video and poster
REM               in [name]_files. Those files may be added after the batch runs. Captions come from
REM               [video name].vtt, or else [video name].en.vtt, embedded as a text/vtt block plus the MSL
REM               loader script, which JavaScript removal keeps. A .vtt added later needs another run. A
REM               video saved as a blob: address isn't supported. Links to video files are left as links.
REM Date:         2026-12-01
REM Usage:        Drop folders or .htm/.html files on this file, or run it and drag them into the window
REM               one at a time. Type Q, EXIT or QUIT to quit.
REM Rules:        HTML - Remove JavaScript and fix images.txt beside this file holds the custom
REM               REMOVE, ELEMENT, REPLACE and VIDEO rules, each optionally limited to page addresses
REM               (URL=) and to stages (RUN=). It is created with starter rules on the first run.
REM Dependencies: Windows PowerShell 5.1 and .NET Framework 4.x, both built into Windows 10. The text work is
REM               C# compiled in memory each time the PowerShell starts. Internet access only for web fonts.
REM Assumptions:  A page's resource folder is its file name without the extension, plus _files.
REM               Example: Course 11.html uses the folder Course 11_files.
REM Risk:         MEDIUM. Rewrites HTML files in place and keeps each file's Modified date. Each changed
REM               file is first copied to name.html.bak. An existing .bak is never overwritten. Deletes
REM               .js and .mjs files inside each page's [name]_files folder.
REM Reset path:   Delete the changed file and rename its .bak back to the original name. Files written
REM               into [name]_files can be deleted by hand. Deleted .js files are not recoverable.
REM Helpers:      The embedded PowerShell is written to the - Data folder beside this file and deleted
REM               when you quit with Q, EXIT or QUIT. Closing with the X button leaves it for the next run.

REM -- Work from this folder, keep paths containing exclamation marks intact, and start with a clean exit code.

        cd /d "%~dp0"
        setlocal EnableExtensions DisableDelayedExpansion                                                               & REM Rule #135 deviation 1: filenames (dropped and typed paths) may contain !
        set "EXITCODE=0"

REM -- Settings used throughout the script.

        set "SELF=%~f0"
        set "DATA_DIR=%~dp0- Data"
        set "PS_MAIN=%~dp0- Data\_HTML_Fix_Main.ps1"
        set "PS_WRITER=%~dp0- Data\_HTML_Fix_Writer.ps1"
        set "ROOTSFILE="
        set "OLD_CP="
        set "RULES_FILE=%~dp0HTML - Remove JavaScript and fix images.txt"

REM -- Switch the console to UTF-8 so paths with accented letters reach PowerShell intact.

    REM The original code page is put back at :CLEANUP.
        for /f "tokens=2 delims=:." %%C in ('chcp') do set /a "OLD_CP=%%C" >nul 2>&1
        chcp 65001 >nul

REM -- Create the - Data folder and write the PowerShell helper into it.

        if not exist "%DATA_DIR%\" md "%DATA_DIR%" >nul 2>&1
        if not exist "%DATA_DIR%\" (
            echo.
            echo   ERROR: Could not create the - Data folder beside this file.
            set "EXITCODE=1"
            pause
            goto :CLEANUP
        )
        call :BUILD_PS1
        if errorlevel 1 (
            echo.
            echo   ERROR: Could not write the PowerShell helper.
            set "EXITCODE=1"
            pause
            goto :CLEANUP
        )

REM -- A drop run collects every dropped item, and a plain launch goes straight to the instructions.

        if "%~1"=="" goto :SHOW_INSTRUCTIONS
        set "ROOTSFILE=%DATA_DIR%\_roots_%RANDOM%.txt"
        if exist "%ROOTSFILE%" del /F /Q "%ROOTSFILE%" >nul 2>&1

    :ARG_LOOP

        if "%~1"=="" goto :ARGS_DONE
        set "CURRENT_ARG=%~1"
        setlocal EnableDelayedExpansion                                                                                 & REM Writes the path with !VAR! so its contents are never parsed
        >> "!ROOTSFILE!" echo(!CURRENT_ARG!
        endlocal
        shift
        goto :ARG_LOOP

    :ARGS_DONE

        echo.
        echo  +----------------------------------------------------------+
        echo  ^|  HTML - REMOVE JAVASCRIPT AND FIX IMAGES                 ^|
        echo  ^|                                                          ^|
        echo  ^|  Input received by drag-and-drop.                        ^|
        echo  ^|  Processing the dropped items now.                       ^|
        echo  +----------------------------------------------------------+
        call :PROCESS
        echo.
        pause

    REM Fall through to the instructions. No goto here (Rule #132).
        set "ROOTSFILE="

REM -- The interactive path shows the instructions, then takes one path at a time until Q, EXIT or QUIT.

    :SHOW_INSTRUCTIONS

        echo.
        echo  +----------------------------------------------------------+
        echo  ^|  HTML - REMOVE JAVASCRIPT AND FIX IMAGES                 ^|
        echo  ^|                                                          ^|
        echo  ^|  Cleans SingleFile pages: removes JavaScript, moves      ^|
        echo  ^|  embedded images, fonts and styles into the page's own   ^|
        echo  ^|  [name]_files folder, then pretty-prints the page.       ^|
        echo  ^|                                                          ^|
        echo  ^|  At the prompt below, enter ONE of these:                ^|
        echo  ^|    - A folder path. All subfolders are included.         ^|
        echo  ^|    - A single .htm or .html file path.                   ^|
        echo  ^|    - Q, EXIT or QUIT to quit.                            ^|
        echo  ^|                                                          ^|
        echo  ^|  Tip: drag a folder or file from Explorer into this      ^|
        echo  ^|  window to paste its path.                               ^|
        echo  ^|                                                          ^|
        echo  ^|  Each changed file is first saved as name.html.bak.      ^|
        echo  ^|  Custom rules: the .txt file with this same name.        ^|
        echo  +----------------------------------------------------------+

    :INPUT_LOOP

        echo.
        echo   Drop or type a folder or .htm/.html file path. Q, EXIT or QUIT quits.
        set "INPUT_PATH="
        <nul set /p "= > "
        set /p "INPUT_PATH="                                                                                            & REM Rule #69: delayed expansion is off during capture
        setlocal EnableDelayedExpansion
        if /i "!INPUT_PATH!"=="q" ( endlocal & goto :CLEANUP )
        if /i "!INPUT_PATH!"=="exit" ( endlocal & goto :CLEANUP )
        if /i "!INPUT_PATH!"=="quit" ( endlocal & goto :CLEANUP )
        if not defined INPUT_PATH (
            endlocal
            echo   ERROR: No path entered.
            goto :INPUT_LOOP
        )
        set "INPUT_PATH=!INPUT_PATH:"=!"                                                                                & REM Strip the quotes Explorer adds
        if not exist "!INPUT_PATH!" (
            endlocal
            echo   ERROR: Path not found.
            goto :INPUT_LOOP
        )
        endlocal & set "TYPED_PATH=%INPUT_PATH%"
        set "ROOTSFILE=%DATA_DIR%\_roots_%RANDOM%.txt"
        if exist "%ROOTSFILE%" del /F /Q "%ROOTSFILE%" >nul 2>&1
        setlocal EnableDelayedExpansion                                                                                 & REM Writes the path with !VAR! so its contents are never parsed
        > "!ROOTSFILE!" echo(!TYPED_PATH!
        endlocal
        call :PROCESS
        set "ROOTSFILE="
        goto :INPUT_LOOP

REM -- Both paths call this to run the PowerShell helper on the items listed in the roots file.

    :PROCESS

    REM The helper is rebuilt if another copy of this script already deleted it on quit.
        if not exist "%PS_MAIN%" call :BUILD_PS1
        powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_MAIN%" -RootsFile "%ROOTSFILE%" -RulesFile "%RULES_FILE%"
        set "_PS_EC=%ERRORLEVEL%"
        if exist "%ROOTSFILE%" del /F /Q "%ROOTSFILE%" >nul 2>&1
        if not "%_PS_EC%"=="0" set "EXITCODE=1"
        goto :EOF

REM -- Write the embedded PowerShell to the - Data folder with LF endings and no BOM (Rule #68 Method B).

    :BUILD_PS1

    REM Step 1 writes a small reader with redirect-first echo. Step 2 runs it to copy the marked section.
        > "%PS_WRITER%" echo param([string]$Bat, [string]$Out, [string]$StartMark, [string]$EndMark)
        >> "%PS_WRITER%" echo $sb = New-Object System.Text.StringBuilder
        >> "%PS_WRITER%" echo $copy = $false
        >> "%PS_WRITER%" echo foreach ($line in [System.IO.File]::ReadAllLines($Bat)) {
        >> "%PS_WRITER%" echo     if ($line -eq $EndMark) { break }
        >> "%PS_WRITER%" echo     if ($copy) { [void]$sb.Append($line).Append([char]10) }
        >> "%PS_WRITER%" echo     if ($line -eq $StartMark) { $copy = $true }
        >> "%PS_WRITER%" echo }
        >> "%PS_WRITER%" echo [System.IO.File]::WriteAllText($Out, $sb.ToString(), [System.Text.UTF8Encoding]::new($false))
        powershell -NoProfile -ExecutionPolicy Bypass -File "%PS_WRITER%" "%SELF%" "%PS_MAIN%" "###PS1_START###" "###PS1_END###"
        set "_PS_EC=%ERRORLEVEL%"
        del /F /Q "%PS_WRITER%" >nul 2>&1
        if not exist "%PS_MAIN%" set "_PS_EC=1"
        exit /b %_PS_EC%

REM -- Delete this run's helper files, put the code page back and return the exit code.

    :CLEANUP

        if exist "%PS_WRITER%" del /F /Q "%PS_WRITER%" >nul 2>&1
        if exist "%PS_MAIN%" del /F /Q "%PS_MAIN%" >nul 2>&1
        if defined ROOTSFILE if exist "%ROOTSFILE%" del /F /Q "%ROOTSFILE%" >nul 2>&1
        rd "%DATA_DIR%" >nul 2>&1                                                                                       & REM Removes - Data only when empty; rd never deletes a folder holding files
        if defined OLD_CP chcp %OLD_CP% >nul
        endlocal & exit /b %EXITCODE%

REM -- Everything below is the embedded PowerShell. cmd never runs these lines.

###PS1_START###
param([string]$RootsFile, [string]$RulesFile)

$ErrorActionPreference = 'Stop'

$CRLF = [string][char]13 + [char]10
$LF = [string][char]10

# ---- Rules file ------------------------------------------------------------

$RulesHeader = @'
# HTML - Remove JavaScript and fix images.txt
# Custom rules, applied in the order listed here.
#
# Rule types:
#   REMOVE   deletes everything from the START text through the END text, every time START appears.
#   ELEMENT  deletes a whole element: from an opening tag that begins with the START text through that
#            element's own closing tag. Tags nested inside it are counted, so they don't end it early.
#   REPLACE  swaps every copy of the OLD text for the NEW text. Leave NEW= empty to delete OLD.
#   VIDEO    replaces everything inside the element found by START with a plain HTML5 video player,
#            built from the player inside it. The element's own opening and closing tags stay.
#
# Several START= lines (or END= or OLD= lines) match pieces that follow each other with nothing but
# spaces or line breaks between them. ELEMENT and VIDEO work on the element opened by the first START=
# line. Several NEW= lines are written out as separate lines.
#
# URL= limits a rule to pages saved from matching addresses. Add one URL= line per address.
# * matches any run of characters and ? matches exactly one. Upper and lower case are ignored.
# The pattern must cover the whole address, so end it with * to cover a whole site.
# A rule with no URL= line applies to every page. A page whose address can't be found skips every
# rule that has a URL= line.
#
# RUN= picks the stages a rule runs in, separated by commas, in any mix:
#   BROWSING  the live page while browsing (planned userscript)
#   SAVING    the page at SingleFile's save (planned userscript)
#   SAVED     the batch file's first pass, on the page as SingleFile wrote it
#   CLEANED   the batch file's last pass before pretty-printing, on the cleaned page
# A rule with no RUN= line runs at every stage.
#
# START, END and OLD must match the page exactly, including upper and lower case. Each value is one
# line, everything after the first =. Lines starting with # are comments. A blank line ends a rule.
'@

$DefaultRules = $RulesHeader + $LF + @'

REMOVE
START=<style id="ext10">
END=</style>

REMOVE
START=<button id="tm-save-all-imgs-btn"
END=</button>

REMOVE
START=<div><template shadowrootmode="closed"><style>:host{all:initial!important;}
END=</template></div>
'@

# Creates the rules file with starter rules when it does not exist yet. The C# part reads it.
function New-RulesFile([string]$Path) {
    if ([System.IO.File]::Exists($Path)) { return }
    $text = ($DefaultRules -split '\r?\n') -join $CRLF
    [System.IO.File]::WriteAllText($Path, $text + $CRLF, [System.Text.UTF8Encoding]::new($false))
    Write-Host ('  Created the rules file with starter rules: ' + $Path)
}

# ---- C# part ---------------------------------------------------------------

# Every pass on a page's text runs here. It is compiled in memory each time this script starts.
$CSharp = @'
using System;
using System.Collections.Generic;
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace FredHtml
{
    public class Counters
    {
        public int Rules, Scripts, Noscript, JsAttrs, Meta, Embedded, Written, Bad, FontDl, FontFail, Localized, CssFiles, StyleBlocks, Videos, VideoSkipped, Captions;
        public bool ScriptOpen;
    }

    public class Rule
    {
        public string Type;
        public List<string> A = new List<string>();
        public List<string> B = new List<string>();
        public List<Regex> Urls = new List<Regex>();
        public StrSet Run;
        public string BadStage;
        public string Tag = "";
        public int Line;
    }

    // A set of strings. HashSet lives in System.Core, which PowerShell's Add-Type may not reference.
    public class StrSet
    {
        readonly Dictionary<string, bool> d = new Dictionary<string, bool>(StringComparer.Ordinal);

        public StrSet(string words)
        {
            foreach (string w in words.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries)) d[w] = true;
        }

        public bool Contains(string s)
        {
            return d.ContainsKey(s);
        }

        public void Add(string s)
        {
            d[s] = true;
        }
    }

    class Attr
    {
        public string Name, Value, Quote, NewValue;
        public int Index, Length, VIndex, VLength;
        public bool Used, Remove;
    }

    class Cand
    {
        public int Start, Length;
        public string Url;
    }

    class FolderState
    {
        public Dictionary<string, string> UrlToName = new Dictionary<string, string>(StringComparer.Ordinal);
        public Dictionary<string, string> HashToName = new Dictionary<string, string>(StringComparer.Ordinal);
        public Dictionary<string, string> NameOwner = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        public Dictionary<string, string> DiskHash = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
    }

    public class Cleaner
    {
        const RegexOptions IS = RegexOptions.IgnoreCase | RegexOptions.Singleline | RegexOptions.CultureInvariant;
        const RegexOptions I = RegexOptions.IgnoreCase | RegexOptions.CultureInvariant;
        const RegexOptions S = RegexOptions.Singleline | RegexOptions.CultureInvariant;
        const string AttrCore = "(?<n>[^\\s\"'>/=]+)(?:\\s*=\\s*(?<v>\"[^\"]*\"|'[^']*'|[^\\s>]*))?";
        const string ImgTag = "<img\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>";
        const string UserAgent = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";

        static readonly string[] Stages = { "BROWSING", "SAVING", "SAVED", "CLEANED" };
        static readonly string[] NameAttrs = { "data-src", "data-original", "data-original-src", "data-lazy-src", "data-orig-file", "data-full-src", "data-actualsrc" };
        static readonly string[] SrcsetAttrs = { "srcset", "imagesrcset" };
        static readonly string[] SrcsetNameAttrs = { "data-sf-original-srcset", "data-srcset", "data-lazy-srcset" };
        static readonly string[] NoNameAttrs = { "alt", "title", "class", "id", "style" };
        static readonly StrSet VoidTags = Set("area base br col embed hr img input keygen link meta param source track wbr");
        static readonly StrSet InlineTags = Set("a abbr acronym audio b bdi bdo big br button canvas cite code data del dfn em font i iframe img input ins kbd label mark meter output picture progress q s samp select small source span strike strong sub sup svg textarea time tt u var video wbr");
        static readonly StrSet RawTags = Set("pre textarea style xmp plaintext script");
        static readonly StrSet PCloser = Set("address article aside blockquote details div dl fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hgroup hr main menu nav ol p pre section table ul li dd dt");
        static readonly StrSet OptionalEnd = Set("li p dt dd tr td th option optgroup tbody thead tfoot");
        static readonly Dictionary<string, string> MimeExt = Map("image/jpeg=jpg image/jpg=jpg image/pjpeg=jpg image/svg+xml=svg image/x-icon=ico image/vnd.microsoft.icon=ico image/x-ms-bmp=bmp image/tiff=tif image/apng=png text/css=css text/plain=txt text/html=html text/javascript=js application/javascript=js application/json=json application/pdf=pdf application/octet-stream=bin audio/mpeg=mp3 application/vnd.ms-fontobject=eot");
        static readonly Dictionary<string, string> SubExt = Map("woff2=woff2 x-font-woff2=woff2 font-woff2=woff2 woff=woff font-woff=woff x-font-woff=woff ttf=ttf x-font-ttf=ttf font-ttf=ttf x-font-truetype=ttf sfnt=ttf otf=otf x-font-otf=otf font-otf=otf x-font-opentype=otf opentype=otf");
        static readonly Dictionary<string, string> VideoTypes = Map("mp4=video/mp4 m4v=video/mp4 webm=video/webm ogv=video/ogg ogg=video/ogg mov=video/quicktime");
        static readonly Dictionary<string, string> LangNames = Map("en=English es=Spanish fr=French de=German it=Italian pt=Portuguese nl=Dutch ja=Japanese zh=Chinese ko=Korean ru=Russian ar=Arabic hi=Hindi");

        static readonly Regex RxScriptClosed = new Regex("<script(?=[\\s/>])[^>]*>.*?</script\\s*>", IS);
        static readonly Regex RxScriptOpen = new Regex("<script(?=[\\s/>]).*\\z", IS);
        static readonly Regex RxScriptEndTag = new Regex("</script\\s*>\\z", I);
        static readonly Regex RxNoscriptDup = new Regex("(?<outer>" + ImgTag + ")\\s*<noscript\\b[^>]*>(?<inner>\\s*(?:" + ImgTag + "\\s*)+)</noscript\\s*>", IS);
        static readonly Regex RxNoscript = new Regex("<noscript\\b[^>]*>(?<inner>.*?)</noscript\\s*>", IS);
        static readonly Regex RxImgTag = new Regex(ImgTag, IS);
        static readonly Regex RxNag = new Regex("(enable|turn on|activate|allow)\\s+javascript|javascript\\s+(is\\s+)?(disabled|required|turned off|not enabled|must be enabled|needs to be enabled)|requires?\\s+javascript|without\\s+javascript|javascript\\s+support", I);
        static readonly Regex RxPixel = new Regex("\\b(width|height)\\s*=\\s*[\"']?[01](px)?[\"']?(?=[\\s/>])", I);
        static readonly Regex RxStripTags = new Regex("<[^>]*>", S);
        static readonly Regex RxSrcAttr = new Regex("\\ssrc\\s*=\\s*(?:\"(?<v>[^\"]*)\"|'(?<v>[^']*)'|(?<v>[^\\s>]+))", I);
        static readonly Regex RxStyleBlock = new Regex("(?<open><style\\b[^>]*>)(?<body>.*?)(?<close></style\\s*>)", IS);
        static readonly Regex RxTag = new Regex("<(?<tn>[A-Za-z][A-Za-z0-9:-]*)(?<attrs>(?:\\s+" + AttrCore + ")*)\\s*/?>", S);
        static readonly Regex RxAttr = new Regex("\\s+" + AttrCore, S);
        static readonly Regex RxJsHint = new Regex("\\son[a-z]+\\s*=|javascript:|^<link\\b", I);
        static readonly Regex RxOnAttr = new Regex("^on[a-z]+$", RegexOptions.CultureInvariant);
        static readonly Regex RxMetaBase = new Regex("<(?<tn>meta|base)\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>", I);
        static readonly Regex RxCharset = new Regex("\\scharset\\s*=|http-equiv\\s*=\\s*[\"']?\\s*content-type", I);
        static readonly Regex RxDataUri = new Regex("^\\s*data:(?<type>[A-Za-z0-9.+-]+)/(?<sub>[^;,\\s]+)(?<params>(?:;[^;,]*)*),(?<payload>.*?)\\s*$", IS);
        static readonly Regex RxCssData = new Regex("(?:/\\*\\s*original URL:\\s*(?<orig>[^*]*?)\\s*\\*/\\s*)?url\\(\\s*(?:\"(?<dq>data:[^\"]*)\"|'(?<sq>data:[^']*)'|&quot;(?<eq>data:.*?)&quot;|(?<bare>data:[^\"'\\s)]*))\\s*\\)", IS);
        static readonly Regex RxDataAny = new Regex("data:[A-Za-z0-9.+-]+/", I);
        static readonly Regex RxDataStart = new Regex("^\\s*data:[A-Za-z0-9.+-]+/", I);
        static readonly Regex RxHttp = new Regex("^\\s*(?:https?:)?//", I);
        static readonly Regex RxHttpHint = new Regex("https?:|=\\s*[\"']?//|url\\(", I);
        static readonly Regex RxNotUrl = new Regex("^\\s*(data|javascript|about|blob|mailto):", I);
        static readonly Regex RxImageExt = new Regex("\\.(png|jpe?g|jpe|jfif|gif|webp|svg|avif|bmp|ico|tiff?|apng)$", I);
        static readonly Regex RxBadName = new Regex("[\\x00-\\x1F<>:\"/\\\\|?*]");
        static readonly Regex RxReserved = new Regex("^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\\..*)?$", I);
        static readonly Regex RxFontFace = new Regex("@font-face\\s*\\{[^{}]*\\}", I);
        static readonly Regex RxCssHttp = new Regex("url\\(\\s*(?<q>[\"']?)(?<u>(?:https?:)?//[^\"'\\s)]+)\\k<q>\\s*\\)", I);
        static readonly Regex RxCssAnyUrl = new Regex("url\\(\\s*(?<q>[\"']?)(?<u>.*?)\\k<q>\\s*\\)", IS);
        static readonly Regex RxCssImport = new Regex("@import\\s+(?<q>[\"'])(?<u>[^\"']*)\\k<q>", I);
        static readonly Regex RxCustomPropUrl = new Regex("--[\\w-]+\\s*:[^;{}]*url\\(", I);
        static readonly Regex RxProtect = new Regex("<template\\b.*?</template\\s*>|<svg\\b.*?</svg\\s*>", IS);
        static readonly Regex RxCssLocalRef = new Regex("^(data:|https?:|//|/|#|about:|blob:)", I);
        static readonly Regex RxCssTok = new Regex("/\\*.*?\\*/|\\\\.|\"(?:\\\\.|[^\"\\\\])*\"|'(?:\\\\.|[^'\\\\])*'|[{};]|[^{};\"'/\\\\]+|/|.", S);
        static readonly Regex RxToken = new Regex("<!--.*?-->|<!\\[CDATA\\[.*?\\]\\]>|<![^>]*>|<\\?[^>]*>|<(?<close>/)?(?<tn>[A-Za-z][A-Za-z0-9:-]*)(?:\\s+" + AttrCore + ")*\\s*(?<self>/)?>", S);
        static readonly Regex RxPreserve = new Regex("<pre\\b.*?</pre\\s*>|<textarea\\b.*?</textarea\\s*>", IS);
        static readonly Regex RxNewline = new Regex("\\r\\n|\\n|\\r");
        static readonly Regex RxBlankLine = new Regex("^[ \\t]*(?:\\r\\n|\\n|\\r)", RegexOptions.Multiline);
        static readonly Regex RxTrailingWs = new Regex("[ \\t]+(?=\\r\\n|\\n|\\r|\\z)");
        static readonly Regex RxWsOnly = new Regex("^[ \\t\\r\\n\\f]*\\z");
        static readonly Regex RxWs = new Regex("\\s+");
        static readonly Regex RxSingleFileUrl = new Regex("<!--\\s*Page saved with SingleFile\\s+url:\\s*(?<u>\\S+)", I);
        static readonly Regex RxLinkTag = new Regex("<link\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>", I);
        static readonly Regex RxMetaTag = new Regex("<meta\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>", I);
        static readonly Regex RxHtmlLang = new Regex("<html\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>", I);
        static readonly Regex RxStartTag = new Regex("^<(?<tn>[A-Za-z][A-Za-z0-9:-]*)");
        static readonly Regex RxVideoJs = new Regex("(^|\\s)video-js(\\s|$)", I);
        static readonly Regex RxNumber = new Regex("^\\s*(?<n>\\d+(?:\\.\\d+)?)\\s*(px)?\\s*$", I);
        static readonly Regex RxStyleWidth = new Regex("(?:^|;)\\s*width\\s*:\\s*(?<n>\\d+(?:\\.\\d+)?)px", I);
        static readonly Regex RxStyleHeight = new Regex("(?:^|;)\\s*height\\s*:\\s*(?<n>\\d+(?:\\.\\d+)?)px", I);
        static readonly Regex RxVideoEl = new Regex("<video\\b(?:\"[^\"]*\"|'[^']*'|[^>\"'])*>.*?</video\\s*>", IS);
        static readonly Regex RxBlob = new Regex("^\\s*blob:", I);
        static readonly Regex RxVttNext = new Regex("\\G\\s*<script\\b[^>]*\\btype\\s*=\\s*[\"']?text/vtt\\b", I);
        static readonly Regex RxVideoExt = new Regex("\\.(mp4|m4v|webm|ogv|ogg|mov)$", I);

        readonly List<Rule> rules;
        public readonly List<string> Warnings = new List<string>();
        readonly Dictionary<string, FolderState> folders = new Dictionary<string, FolderState>(StringComparer.OrdinalIgnoreCase);
        readonly StrSet failedUrls = new StrSet("");
        readonly Dictionary<string, Regex> rawEnd = new Dictionary<string, Regex>(StringComparer.Ordinal);
        readonly SHA1 sha1 = SHA1.Create();

        Counters c;
        string filesDir, folderLink, pageLang, nl;
        FolderState st;
        bool cssHtmlDecode;
        List<string> keepList;
        string keepMark;
        // Subtitle text embedded in the page is held out of every pass under a marker and put back at the end.
        List<string> vttList;
        string vttMark;

        // The MSL loader, character for character. It turns each text/vtt block before it into a <track>.
        const string Loader = @"(function(){var s=document.currentScript;if(!s)return;var v=s.previousElementSibling,b=[];while(v&&v.tagName!=='VIDEO'){if(v.tagName==='SCRIPT'&&v.type==='text/vtt')b.unshift(v);v=v.previousElementSibling;}if(!v)return;b.forEach(function(e){var t=(e.textContent||'').replace(/<\\\/(script)/gi,'</$1');var k=document.createElement('track');k.kind='subtitles';k.srclang=e.getAttribute('data-srclang')||'en';k.label=e.getAttribute('data-label')||k.srclang;k.src=URL.createObjectURL(new Blob([t],{type:'text/vtt'}));if(e.hasAttribute('data-default'))k.default=true;v.appendChild(k);});})();";
        static readonly Regex RxCloseScript = new Regex("</(script)", I);

        public Cleaner(string rulesPath)
        {
            try { ServicePointManager.SecurityProtocol = ServicePointManager.SecurityProtocol | SecurityProtocolType.Tls12; } catch (Exception) { }
            rules = ReadRules(rulesPath);
        }

        static StrSet Set(string words)
        {
            return new StrSet(words);
        }

        static Dictionary<string, string> Map(string pairs)
        {
            var d = new Dictionary<string, string>(StringComparer.Ordinal);
            foreach (string p in pairs.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries))
            {
                int eq = p.IndexOf('=');
                d[p.Substring(0, eq)] = p.Substring(eq + 1);
            }
            return d;
        }

        static bool IsWs(char ch)
        {
            return ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' || ch == '\f';
        }

        static bool Has(string[] list, string s)
        {
            return Array.IndexOf(list, s) >= 0;
        }

        // ---- Rules file --------------------------------------------------------

        // A URL pattern: * is any run of characters, ? is one character, the rest is literal.
        static Regex UrlRegex(string pattern)
        {
            string rx = Regex.Escape(pattern.Trim()).Replace("\\*", ".*").Replace("\\?", ".");
            return new Regex("^" + rx + "$", I);
        }

        List<Rule> ReadRules(string path)
        {
            var list = new List<Rule>();
            Rule cur = null;
            int n = 0;
            foreach (string line in File.ReadAllLines(path, Encoding.UTF8))
            {
                n++;
                if (line.StartsWith("#")) continue;
                if (line.Trim().Length == 0) { cur = null; continue; }
                string t = line.Trim().ToUpperInvariant();
                if (t == "REMOVE" || t == "REPLACE" || t == "ELEMENT" || t == "VIDEO")
                {
                    cur = new Rule();
                    cur.Type = t;
                    cur.Line = n;
                    list.Add(cur);
                    continue;
                }
                if (cur == null) continue;
                int eq = line.IndexOf('=');
                if (eq < 0) continue;
                string key = line.Substring(0, eq).Trim().ToUpperInvariant();
                string val = line.Substring(eq + 1);
                if (key == "START" || key == "OLD") { if (val.Length > 0) cur.A.Add(val); }
                else if (key == "END") { if (val.Length > 0) cur.B.Add(val); }
                else if (key == "NEW") cur.B.Add(val);
                else if (key == "URL") { if (val.Trim().Length > 0) cur.Urls.Add(UrlRegex(val)); }
                else if (key == "RUN")
                {
                    if (cur.Run == null) cur.Run = new StrSet("");
                    foreach (string part in val.Split(','))
                    {
                        string v = part.Trim().ToUpperInvariant();
                        if (v.Length == 0) continue;
                        if (Has(Stages, v)) cur.Run.Add(v); else cur.BadStage = part.Trim();
                    }
                }
            }
            var good = new List<Rule>();
            foreach (Rule r in list)
            {
                if (r.BadStage != null)
                {
                    Warnings.Add("The rule starting on line " + r.Line + " of the rules file has an unknown RUN= stage (" + r.BadStage + ") and was skipped.");
                    continue;
                }
                bool ok = r.A.Count > 0;
                if (r.Type == "REMOVE" && r.B.Count == 0) ok = false;
                if (ok && (r.Type == "ELEMENT" || r.Type == "VIDEO"))
                {
                    Match sm = RxStartTag.Match(r.A[0]);
                    if (sm.Success) r.Tag = sm.Groups["tn"].Value.ToLowerInvariant(); else ok = false;
                }
                if (!ok)
                {
                    Warnings.Add("The rule starting on line " + r.Line + " of the rules file is incomplete and was skipped.");
                    continue;
                }
                good.Add(r);
            }
            return good;
        }

        // The address the page was saved from: SingleFile's url: comment, then the canonical link, then og:url.
        static string GetPageUrl(string text)
        {
            Match m = RxSingleFileUrl.Match(text);
            if (m.Success) return m.Groups["u"].Value;
            foreach (Match lm in RxLinkTag.Matches(text))
            {
                List<Attr> attrs = ReadAttrs(lm.Value);
                if (Regex.IsMatch(AttrValue(attrs, "rel"), "\\bcanonical\\b", I))
                {
                    string h = AttrValue(attrs, "href").Trim();
                    if (h.Length > 0) return h;
                }
            }
            foreach (Match mm in RxMetaTag.Matches(text))
            {
                List<Attr> attrs = ReadAttrs(mm.Value);
                if (string.Equals(AttrValue(attrs, "property"), "og:url", StringComparison.OrdinalIgnoreCase))
                {
                    string ct = AttrValue(attrs, "content").Trim();
                    if (ct.Length > 0) return ct;
                }
            }
            return null;
        }

        static bool UrlOk(Rule r, string pageUrl)
        {
            if (r.Urls.Count == 0) return true;
            if (string.IsNullOrEmpty(pageUrl)) return false;
            foreach (Regex rx in r.Urls) if (rx.IsMatch(pageUrl)) return true;
            return false;
        }

        // Finds the pieces in order with nothing but spaces or line breaks between them.
        static bool FindSeq(string text, List<string> pieces, int from, out int s, out int e)
        {
            int pos = from;
            while (true)
            {
                s = text.IndexOf(pieces[0], pos, StringComparison.Ordinal);
                if (s < 0) { e = -1; return false; }
                int p = s + pieces[0].Length;
                bool ok = true;
                for (int i = 1; i < pieces.Count; i++)
                {
                    while (p < text.Length && IsWs(text[p])) p++;
                    string piece = pieces[i];
                    if (p + piece.Length > text.Length || string.CompareOrdinal(text, p, piece, 0, piece.Length) != 0) { ok = false; break; }
                    p += piece.Length;
                }
                if (ok) { e = p; return true; }
                pos = s + 1;
            }
        }

        Regex RawEnd(string name)
        {
            Regex rx;
            if (!rawEnd.TryGetValue(name, out rx))
            {
                rx = new Regex("</" + Regex.Escape(name) + "\\s*>", I);
                rawEnd[name] = rx;
            }
            return rx;
        }

        // Where an element ends, given the position just after its opening tag. Nested tags are counted, and end tags the
        // page leaves out are worked out the way a browser does. closeStart is where its own end tag starts, if it has one.
        int FindElementEnd(string text, int from, string name, out int closeStart)
        {
            var stack = new List<string>();
            stack.Add(name);
            Match m = RxToken.Match(text, from);
            while (m.Success)
            {
                int next = m.Index + m.Length;
                Group tg = m.Groups["tn"];
                if (tg.Success)
                {
                    string n = tg.Value.ToLowerInvariant();
                    if (!m.Groups["close"].Success)
                    {
                        CloseImplied(stack, n);
                        if (stack.Count == 0) { closeStart = m.Index; return m.Index; }
                        if (RawTags.Contains(n))
                        {
                            Match em = RawEnd(n).Match(text, next);
                            if (!em.Success) { closeStart = text.Length; return text.Length; }
                            next = em.Index + em.Length;
                        }
                        else if (!VoidTags.Contains(n) && !m.Groups["self"].Success) stack.Add(n);
                    }
                    else
                    {
                        int i = stack.LastIndexOf(n);
                        if (i >= 0)
                        {
                            stack.RemoveRange(i, stack.Count - i);
                            if (stack.Count == 0) { closeStart = m.Index; return next; }
                        }
                        else if (OptionalEnd.Contains(name)) { closeStart = m.Index; return m.Index; }
                    }
                }
                m = RxToken.Match(text, next);
            }
            closeStart = text.Length;
            return text.Length;
        }

        string ApplyRules(string text, string stage)
        {
            string pageUrl = GetPageUrl(text);
            foreach (Rule r in rules)
            {
                if (r.Run != null && !r.Run.Contains(stage)) continue;
                if (!UrlOk(r, pageUrl)) continue;
                if (r.Type == "ELEMENT" || r.Type == "VIDEO") text = ApplyElementRule(text, r);
                else if (r.Type == "REPLACE") text = ApplyReplaceRule(text, r);
                else text = ApplyRemoveRule(text, r);
            }
            return text;
        }

        string ApplyRemoveRule(string text, Rule r)
        {
            var sb = new StringBuilder();
            int pos = 0, s, e, s2, e2;
            bool hit = false;
            while (FindSeq(text, r.A, pos, out s, out e))
            {
                if (!FindSeq(text, r.B, e, out s2, out e2)) break;
                sb.Append(text, pos, s - pos);
                pos = e2;
                c.Rules++;
                hit = true;
            }
            if (!hit) return text;
            sb.Append(text, pos, text.Length - pos);
            return sb.ToString();
        }

        string ApplyReplaceRule(string text, Rule r)
        {
            string repl = string.Join(nl, r.B.ToArray());
            var sb = new StringBuilder();
            int pos = 0, s, e;
            bool hit = false;
            while (FindSeq(text, r.A, pos, out s, out e))
            {
                sb.Append(text, pos, s - pos).Append(repl);
                pos = e;
                c.Rules++;
                hit = true;
            }
            if (!hit) return text;
            sb.Append(text, pos, text.Length - pos);
            return sb.ToString();
        }

        string ApplyElementRule(string text, Rule r)
        {
            int pos = 0, s, e;
            while (FindSeq(text, r.A, pos, out s, out e))
            {
                Match om = RxToken.Match(text, s);
                if (!om.Success || om.Index != s || om.Groups["close"].Success || !om.Groups["tn"].Success || om.Groups["tn"].Value.ToLowerInvariant() != r.Tag)
                {
                    pos = s + 1;
                    continue;
                }
                int tagEnd = om.Index + om.Length;
                int end, closeStart;
                if (VoidTags.Contains(r.Tag) || om.Groups["self"].Success) { end = tagEnd; closeStart = tagEnd; }
                else end = FindElementEnd(text, tagEnd, r.Tag, out closeStart);
                if (r.Type == "ELEMENT")
                {
                    text = text.Substring(0, s) + text.Substring(end);
                    c.Rules++;
                    pos = s;
                    continue;
                }
                string video = BuildVideo(text.Substring(tagEnd, closeStart - tagEnd), false);
                if (video == null)
                {
                    c.VideoSkipped++;
                    pos = s + 1;
                    continue;
                }
                text = text.Substring(0, tagEnd) + nl + video + nl + text.Substring(closeStart);
                c.Videos++;
                pos = s + 1;
            }
            return text;
        }

        // ---- VIDEO rule --------------------------------------------------------

        static string UsableUrl(string v)
        {
            if (v == null) return null;
            v = WebUtility.HtmlDecode(v).Trim();
            if (v.Length == 0 || RxNotUrl.IsMatch(v)) return null;
            return v;
        }

        // A link into [name]_files for a URL. Links already pointing there are kept. The file is assumed to be present.
        string ToLocal(string url)
        {
            if (url.StartsWith(folderLink + "/", StringComparison.OrdinalIgnoreCase)) return url;
            string name = NameFromUrl(url);
            if (name == null) return null;
            return FormatLink(name);
        }

        static string Attribute(string name, string value)
        {
            return " " + name + "=\"" + value.Replace("&", "&amp;").Replace("\"", "&quot;") + "\"";
        }

        static string PxValue(string v)
        {
            Match m = RxNumber.Match(v ?? "");
            return m.Success ? m.Groups["n"].Value : null;
        }

        static string StylePx(string style, Regex rx)
        {
            Match m = rx.Match(style ?? "");
            return m.Success ? m.Groups["n"].Value : null;
        }

        // Builds a plain HTML5 video from a player's markup. Returns null when no video file can be found.
        // noCaptions: the page already has a caption block after this video, so none is added.
        string BuildVideo(string inner, bool noCaptions)
        {
            List<Attr> va = null, pa = null;
            var sources = new List<List<Attr>>();
            var tracks = new List<List<Attr>>();
            var anchors = new List<List<Attr>>();
            foreach (Match m in RxTag.Matches(inner))
            {
                string tn = m.Groups["tn"].Value.ToLowerInvariant();
                List<Attr> at = ReadAttrs(m.Groups["attrs"].Value);
                if (tn == "video" && va == null) va = at;
                else if (tn == "source") sources.Add(at);
                else if (tn == "track") tracks.Add(at);
                else if (tn == "a") anchors.Add(at);
                if (pa == null && RxVideoJs.IsMatch(AttrValue(at, "class"))) pa = at;
            }
            if (va == null) return null;
            if (pa == null) pa = va;

            string src = UsableUrl(AttrValue(va, "src"));
            if (src == null) foreach (List<Attr> sa in sources) { src = UsableUrl(AttrValue(sa, "src")); if (src != null) break; }
            if (src == null) src = UsableUrl(AttrValue(va, "data-sf-original-src"));
            if (src == null)
            {
                foreach (List<Attr> aa in anchors)
                {
                    string h = UsableUrl(AttrValue(aa, "href"));
                    if (h != null && NameFromUrl(h) != null && RxVideoExt.IsMatch(NameFromUrl(h))) { src = h; break; }
                }
            }
            if (src == null) return null;
            string videoLink = ToLocal(src);
            if (videoLink == null) return null;
            string videoName = NameFromUrl(src) ?? "";
            string ext = Path.GetExtension(videoName).TrimStart('.').ToLowerInvariant();
            string type;
            if (!VideoTypes.TryGetValue(ext, out type)) type = "video/mp4";

            string poster = null;
            string pv = AttrValue(va, "poster");
            string posterOrig = UsableUrl(AttrValue(va, "data-sf-original-poster"));
            if (RxDataStart.IsMatch(pv))
            {
                string srcName = (posterOrig != null && NameFromUrl(posterOrig) != null) ? posterOrig : null;
                poster = ConvertOneUri(pv, true, srcName);
            }
            else if (UsableUrl(pv) != null) poster = ToLocal(UsableUrl(pv));
            else if (posterOrig != null) poster = ToLocal(posterOrig);

            string lang, label;
            PlayerLang(pa, out lang, out label);

            string w = PxValue(AttrValue(va, "width")), h2 = PxValue(AttrValue(va, "height"));
            if (w == null || h2 == null) { w = StylePx(AttrValue(va, "style"), RxStyleWidth); h2 = StylePx(AttrValue(va, "style"), RxStyleHeight); }
            if (w == null || h2 == null) { w = StylePx(AttrValue(pa, "style"), RxStyleWidth); h2 = StylePx(AttrValue(pa, "style"), RxStyleHeight); }

            var sb = new StringBuilder("<video controls");
            if (HasAttr(va, "autoplay")) sb.Append(" autoplay");
            if (HasAttr(va, "loop")) sb.Append(" loop");
            if (HasAttr(va, "muted")) sb.Append(" muted");
            string preload = AttrValue(va, "preload").Trim();
            if (preload.Length > 0) sb.Append(Attribute("preload", preload));
            if (w != null && h2 != null) sb.Append(Attribute("width", w)).Append(Attribute("height", h2));
            else sb.Append(Attribute("style", "width:100%;height:auto"));
            if (poster != null) sb.Append(Attribute("poster", poster));
            string aria = AttrValue(pa, "aria-label").Trim();
            if (aria.Length == 0) aria = AttrValue(va, "aria-label").Trim();
            if (aria.Length > 0) sb.Append(Attribute("aria-label", aria));
            sb.Append(">").Append(nl);
            sb.Append("<source").Append(Attribute("src", videoLink)).Append(Attribute("type", type)).Append(">").Append(nl);

            bool anyTrack = false;
            foreach (List<Attr> ta in tracks)
            {
                string tv = AttrValue(ta, "src");
                string tlink = null;
                if (RxDataStart.IsMatch(tv)) tlink = ConvertOneUri(tv, true, null);
                else if (UsableUrl(tv) != null) tlink = ToLocal(UsableUrl(tv));
                if (tlink == null) continue;
                string kind = AttrValue(ta, "kind").Trim();
                string tl = AttrValue(ta, "srclang").Trim();
                string tlabel = AttrValue(ta, "label").Trim();
                sb.Append("<track").Append(Attribute("src", tlink)).Append(Attribute("kind", kind.Length > 0 ? kind : "subtitles"));
                sb.Append(Attribute("srclang", tl.Length > 0 ? tl : lang)).Append(Attribute("label", tlabel.Length > 0 ? tlabel : label));
                if (HasAttr(ta, "default") || !anyTrack) sb.Append(" default");
                sb.Append(">").Append(nl);
                anyTrack = true;
            }
            sb.Append("Your browser does not support the video tag.").Append(nl).Append("</video>");
            // The captions file is in [name]_files, named like the video with .vtt or .en.vtt. Its text goes into the page
            // as a text/vtt block followed by the loader (the MSL method). No file, no captions.
            if (!anyTrack && !noCaptions && videoName.Length > 0)
            {
                string caps = CaptionBlocks(videoName, lang, label);
                if (caps != null) sb.Append(caps);
            }
            return sb.ToString();
        }

        void PlayerLang(List<Attr> pa, out string lang, out string label)
        {
            lang = AttrValue(pa, "lang").Trim();
            if (lang.Length == 0) lang = pageLang;
            if (string.IsNullOrEmpty(lang)) lang = "en";
            lang = lang.ToLowerInvariant();
            string short2 = lang.Length >= 2 ? lang.Substring(0, 2) : lang;
            if (!LangNames.TryGetValue(short2, out label)) label = lang;
        }

        // The caption block and loader for a video, from [video name].vtt or else [video name].en.vtt in [name]_files.
        // Starts with a line break. Null when neither file is there.
        string CaptionBlocks(string videoName, string lang, string label)
        {
            string stem = Path.Combine(filesDir, Path.GetFileNameWithoutExtension(videoName));
            string vtt = ReadVtt(stem + ".vtt");
            if (vtt == null)
            {
                vtt = ReadVtt(stem + ".en.vtt");
                if (vtt != null) { lang = "en"; label = LangNames["en"]; }
            }
            if (vtt == null) return null;
            var sb = new StringBuilder(nl);
            sb.Append("<script type=\"text/vtt\"").Append(Attribute("data-srclang", lang)).Append(Attribute("data-label", label));
            sb.Append(" data-default>").Append(StashVtt(vtt)).Append("</script>").Append(nl);
            sb.Append("<script>").Append(Loader).Append("</script>");
            return sb.ToString();
        }

        // ---- Videos on any page ------------------------------------------------

        // Every embedded <video> becomes the plain player pointing at its files in [name]_files, which are assumed to be
        // there or added later. Captions come in when the .vtt is there. A blob: video is left as it is.
        string VideoPass(string text)
        {
            if (text.IndexOf("<video", StringComparison.OrdinalIgnoreCase) < 0) return text;
            var sb = new StringBuilder(text.Length + 1024);
            int pos = 0;
            foreach (Match m in RxVideoEl.Matches(text))
            {
                sb.Append(text, pos, m.Index - pos);
                pos = m.Index + m.Length;
                string done = OneVideo(m.Value, RxVttNext.IsMatch(text, pos));
                sb.Append(done ?? m.Value);
            }
            sb.Append(text, pos, text.Length - pos);
            return sb.ToString();
        }

        // One <video> element. Returns its new markup, or null to leave it.
        string OneVideo(string markup, bool captionsAfter)
        {
            List<Attr> va = null;
            var sources = new List<string>();
            bool tracks = false;
            foreach (Match m in RxTag.Matches(markup))
            {
                string tn = m.Groups["tn"].Value.ToLowerInvariant();
                List<Attr> at = ReadAttrs(m.Groups["attrs"].Value);
                if (tn == "video" && va == null) va = at;
                else if (tn == "source") sources.Add(AttrValue(at, "src"));
                else if (tn == "track") tracks = true;
            }
            if (va == null) return null;
            if (RxBlob.IsMatch(AttrValue(va, "src")) || RxBlob.IsMatch(AttrValue(va, "data-sf-original-src"))) return null;
            foreach (string sv in sources) if (RxBlob.IsMatch(sv)) return null;
            string src = UsableUrl(AttrValue(va, "src"));
            if (src == null) foreach (string sv in sources) { src = UsableUrl(sv); if (src != null) break; }
            if (src == null) src = UsableUrl(AttrValue(va, "data-sf-original-src"));
            if (src == null) return null;
            string name = NameFromUrl(src);
            if (name == null) return null;

            // Already the plain player: no src on the video and every source in [name]_files.
            bool plain = !HasAttr(va, "src") && sources.Count > 0;
            foreach (string sv in sources) if (!sv.StartsWith(folderLink + "/", StringComparison.OrdinalIgnoreCase)) plain = false;
            if (plain)
            {
                if (tracks || captionsAfter) return null;
                string lang, label;
                PlayerLang(va, out lang, out label);
                string caps = CaptionBlocks(name, lang, label);
                if (caps == null) return null;
                c.Captions++;
                return markup + caps;
            }
            string player = BuildVideo(markup, captionsAfter);
            if (player != null) c.Videos++;
            return player;
        }

        // The .vtt file's text with LF line endings and </script written as <\/script, or null when it can't be read.
        static string ReadVtt(string path)
        {
            if (!File.Exists(path)) return null;
            byte[] b;
            try { b = File.ReadAllBytes(path); }
            catch (Exception) { return null; }
            string t;
            if (b.Length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) t = Encoding.UTF8.GetString(b, 3, b.Length - 3);
            else if (b.Length >= 2 && b[0] == 0xFF && b[1] == 0xFE) t = Encoding.Unicode.GetString(b, 2, b.Length - 2);
            else if (b.Length >= 2 && b[0] == 0xFE && b[1] == 0xFF) t = Encoding.BigEndianUnicode.GetString(b, 2, b.Length - 2);
            else
            {
                try { t = new UTF8Encoding(false, true).GetString(b); }
                catch (DecoderFallbackException) { t = Encoding.GetEncoding(1252).GetString(b); }
            }
            t = t.TrimStart('\uFEFF').Replace("\r\n", "\n").Replace('\r', '\n');
            return RxCloseScript.Replace(t, "<\\/$1");
        }

        string StashVtt(string body)
        {
            if (vttMark == null) return body;
            vttList.Add(body);
            return vttMark + (vttList.Count - 1) + vttMark;
        }

        string RestoreVtt(Match m)
        {
            return vttList[int.Parse(m.Groups[1].Value)];
        }

        // ---- Tag attributes ----------------------------------------------------

        static List<Attr> ReadAttrs(string attrsText)
        {
            var list = new List<Attr>();
            foreach (Match am in RxAttr.Matches(attrsText))
            {
                Group vg = am.Groups["v"];
                var a = new Attr();
                a.Name = am.Groups["n"].Value.ToLowerInvariant();
                a.Quote = "";
                a.Index = am.Index;
                a.Length = am.Length;
                a.VIndex = -1;
                if (vg.Success)
                {
                    string raw = vg.Value;
                    a.VIndex = vg.Index;
                    a.VLength = vg.Length;
                    if (raw.Length >= 2 && (raw[0] == '"' || raw[0] == '\'') && raw[raw.Length - 1] == raw[0])
                    {
                        a.Quote = raw[0].ToString();
                        a.Value = raw.Substring(1, raw.Length - 2);
                    }
                    else a.Value = raw;
                }
                list.Add(a);
            }
            return list;
        }

        static string AttrValue(List<Attr> attrs, string name)
        {
            foreach (Attr a in attrs) if (a.Name == name && a.Value != null) return WebUtility.HtmlDecode(a.Value);
            return "";
        }

        static bool HasAttr(List<Attr> attrs, string name)
        {
            foreach (Attr a in attrs) if (a.Name == name) return true;
            return false;
        }

        // Rebuilds a tag after attributes were marked for removal or given new values.
        static string WriteTag(Match m, List<Attr> attrs)
        {
            var edits = new List<int[]>();
            var texts = new List<string>();
            foreach (Attr a in attrs)
            {
                if (a.Remove) { edits.Add(new[] { a.Index, a.Length, texts.Count }); texts.Add(""); }
                else if (a.NewValue != null) { edits.Add(new[] { a.VIndex, a.VLength, texts.Count }); texts.Add(a.Quote + a.NewValue + a.Quote); }
            }
            if (edits.Count == 0) return m.Value;
            edits.Sort(delegate(int[] x, int[] y) { return y[0].CompareTo(x[0]); });
            Group ag = m.Groups["attrs"];
            string attrsText = ag.Value;
            foreach (int[] e in edits) attrsText = attrsText.Substring(0, e[0]) + texts[e[2]] + attrsText.Substring(e[0] + e[1]);
            string whole = m.Value;
            return whole.Substring(0, ag.Index - m.Index) + attrsText + whole.Substring(ag.Index - m.Index + ag.Length);
        }

        static string GetMark(string text)
        {
            for (int ch = 0xE000; ch <= 0xF8FF; ch++) if (text.IndexOf((char)ch) < 0) return ((char)ch).ToString();
            return null;
        }

        // ---- JavaScript --------------------------------------------------------

        // Each script block becomes a marker first, so a line left holding only markers and spaces can be deleted whole.
        // Embedded subtitle blocks and the MSL loader are kept. They wait under their own marker while an unclosed
        // script is cut off, so that cut can't reach them.
        string RemoveScripts(string text)
        {
            int count = 0;
            foreach (Match sm in RxScriptClosed.Matches(text)) if (KeptScript(sm.Value) == 0) count++;
            bool open = RxScriptOpen.IsMatch(RxScriptClosed.Replace(text, ""));
            if (count == 0 && !open)
            {
                if (vttMark != null && text.IndexOf("text/vtt", StringComparison.OrdinalIgnoreCase) >= 0) text = RxScriptClosed.Replace(text, KeepScript);
                return text;
            }
            string mark = GetMark(text + vttMark);
            string hold = mark == null ? null : GetMark(text + vttMark + mark);
            string t;
            scriptMark = mark ?? "";
            heldMark = hold;
            heldList = new List<string>();
            t = RxScriptClosed.Replace(text, KeepScript);
            if (open) t = RxScriptOpen.Replace(t, scriptMark);
            if (mark != null)
            {
                var rxLine = new Regex("(?<=\\A|\\n|\\r)[ \\t]*(?:" + Regex.Escape(mark) + "[ \\t]*)+(?:\\r\\n|\\n|\\r|\\z)");
                t = rxLine.Replace(t, "");
                t = t.Replace(mark, "");
            }
            if (hold != null && heldList.Count > 0)
            {
                var rx = new Regex(Regex.Escape(hold) + "(\\d+)" + Regex.Escape(hold));
                t = rx.Replace(t, RestoreHeld);
            }
            heldMark = null;
            if (open) { count++; c.ScriptOpen = true; }
            c.Scripts += count;
            return t;
        }

        string heldMark;
        List<string> heldList;

        string RestoreHeld(Match m)
        {
            return heldList[int.Parse(m.Groups[1].Value)];
        }

        string scriptMark;

        // 1 for a text/vtt block, 2 for the MSL loader, 0 for any other script.
        static int KeptScript(string block)
        {
            int gt = block.IndexOf('>');
            string open = block.Substring(0, gt + 1);
            Match tm = RxTag.Match(open);
            if (tm.Success && tm.Index == 0 && AttrValue(ReadAttrs(tm.Groups["attrs"].Value), "type").Trim().Equals("text/vtt", StringComparison.OrdinalIgnoreCase)) return 1;
            if (open.Equals("<script>", StringComparison.OrdinalIgnoreCase))
            {
                Match em = RxScriptEndTag.Match(block);
                if (em.Success && block.Substring(gt + 1, em.Index - gt - 1) == Loader) return 2;
            }
            return 0;
        }

        // Keeps a subtitle block, with its text held out of the later passes, and the loader. Any other script goes.
        string KeepScript(Match m)
        {
            int kind = KeptScript(m.Value);
            if (kind == 0) return scriptMark;
            string kept = m.Value;
            if (kind == 1)
            {
                int gt = kept.IndexOf('>');
                Match em = RxScriptEndTag.Match(kept);
                string body = kept.Substring(gt + 1, em.Index - gt - 1);
                if (vttMark != null && body.IndexOf(vttMark, StringComparison.Ordinal) < 0) body = StashVtt(body);
                kept = kept.Substring(0, gt + 1) + body + kept.Substring(em.Index);
            }
            if (heldMark == null) return kept;
            heldList.Add(kept);
            return heldMark + (heldList.Count - 1) + heldMark;
        }

        // An image counts as a placeholder when it has no source or only a tiny embedded one (under about 1 KB).
        static bool IsPlaceholder(string img)
        {
            Match sm = RxSrcAttr.Match(img);
            if (!sm.Success) return true;
            string v = sm.Groups["v"].Value.Trim();
            if (v.Length == 0) return true;
            return v.StartsWith("data:", StringComparison.OrdinalIgnoreCase) && v.Length < 1400;
        }

        string NoscriptDup(Match m)
        {
            c.Noscript++;
            string outer = m.Groups["outer"].Value;
            return IsPlaceholder(outer) ? m.Groups["inner"].Value.Trim() : outer;
        }

        string NoscriptOther(Match m)
        {
            c.Noscript++;
            string inner = m.Groups["inner"].Value;
            string plain = RxStripTags.Replace(inner, " ");
            if (RxNag.IsMatch(plain)) return "";
            if (plain.Trim().Length == 0)
            {
                MatchCollection imgs = RxImgTag.Matches(inner);
                if (imgs.Count > 0)
                {
                    bool allPixels = true;
                    foreach (Match i in imgs) if (!RxPixel.IsMatch(i.Value)) { allPixels = false; break; }
                    if (allPixels) return "";
                }
            }
            return inner;
        }

        string JsTag(Match m)
        {
            string whole = m.Value;
            if (!RxJsHint.IsMatch(whole)) return whole;
            string name = m.Groups["tn"].Value.ToLowerInvariant();
            List<Attr> attrs = ReadAttrs(m.Groups["attrs"].Value);
            if (name == "link")
            {
                string rel = AttrValue(attrs, "rel"), asv = AttrValue(attrs, "as");
                if (Regex.IsMatch(rel, "\\bmodulepreload\\b", I) || (Regex.IsMatch(rel, "\\b(preload|prefetch)\\b", I) && Regex.IsMatch(asv, "^\\s*script\\s*$", I)))
                {
                    c.JsAttrs++;
                    return "";
                }
            }
            foreach (Attr a in attrs)
            {
                if (RxOnAttr.IsMatch(a.Name)) { a.Remove = true; c.JsAttrs++; continue; }
                if (a.Value != null && RxWs.Replace(WebUtility.HtmlDecode(a.Value), "").StartsWith("javascript:", StringComparison.OrdinalIgnoreCase)) { a.Remove = true; c.JsAttrs++; }
            }
            return WriteTag(m, attrs);
        }

        // Keeps only the charset declaration. A base tag would send every local link back to the web, so it goes too.
        string MetaTag(Match m)
        {
            if (string.Equals(m.Groups["tn"].Value, "meta", StringComparison.OrdinalIgnoreCase) && RxCharset.IsMatch(m.Value)) return m.Value;
            c.Meta++;
            return "";
        }

        // ---- File names and links ----------------------------------------------

        static string ExtForMime(string type, string sub)
        {
            string t = type.ToLowerInvariant(), s = sub.ToLowerInvariant(), ext;
            if (MimeExt.TryGetValue(t + "/" + s, out ext)) return ext;
            if (SubExt.TryGetValue(s, out ext)) return ext;
            string clean = Regex.Replace(s, "[^a-z0-9]", "");
            return clean.Length == 0 ? "bin" : clean;
        }

        static string ExtFamily(string ext)
        {
            string e = ext.ToLowerInvariant().TrimStart('.');
            if (e == "jpeg" || e == "jpe" || e == "jfif") return "jpg";
            if (e == "tiff") return "tif";
            if (e == "apng") return "png";
            return e;
        }

        // Last part of a URL, without ?query or #fragment, %xx decoded and made safe as a Windows file name.
        static string NameFromUrl(string url)
        {
            if (string.IsNullOrWhiteSpace(url) || RxNotUrl.IsMatch(url)) return null;
            string u = WebUtility.HtmlDecode(url).Trim();
            if (u.StartsWith("#")) return null;
            int cut = u.IndexOfAny(new[] { '?', '#' });
            if (cut >= 0) u = u.Substring(0, cut);
            int slash = u.LastIndexOfAny(new[] { '/', '\\' });
            string seg = u.Substring(slash + 1);
            try { seg = Uri.UnescapeDataString(seg); } catch (Exception) { }
            seg = RxBadName.Replace(seg, "_").Trim().TrimEnd('.', ' ');
            if (seg.Length == 0 || seg == "." || seg == "..") return null;
            if (RxReserved.IsMatch(seg)) seg = "_" + seg;
            if (seg.Length > 120)
            {
                string ext = Path.GetExtension(seg);
                if (ext.Length > 10) ext = "";
                seg = seg.Substring(0, 120 - ext.Length) + ext;
            }
            return seg;
        }

        // Picks the attribute that names the data held in target: its own data-sf-original- twin first, lazy-load
        // attributes for src only, then any other attribute ending in an image file name.
        static Attr FindNameSource(List<Attr> attrs, Attr target)
        {
            string own = "data-sf-original-" + target.Name;
            foreach (Attr a in attrs)
                if (a != target && !a.Used && a.Name == own && NameFromUrl(a.Value) != null) { a.Used = true; return a; }
            if (target.Name == "src")
                foreach (string n in NameAttrs)
                    foreach (Attr a in attrs)
                        if (a != target && !a.Used && a.Name == n && NameFromUrl(a.Value) != null) { a.Used = true; return a; }
            foreach (Attr a in attrs)
            {
                if (a == target || a.Used) continue;
                if (Has(NoNameAttrs, a.Name) || Has(SrcsetAttrs, a.Name) || Has(SrcsetNameAttrs, a.Name) || Has(NameAttrs, a.Name)) continue;
                if (a.Name.StartsWith("data-sf-original-", StringComparison.Ordinal)) continue;
                string name = NameFromUrl(a.Value);
                if (name != null && RxImageExt.IsMatch(name)) { a.Used = true; return a; }
            }
            return null;
        }

        string HashHex(byte[] bytes)
        {
            return BitConverter.ToString(sha1.ComputeHash(bytes)).Replace("-", "");
        }

        string DiskHash(string path)
        {
            string h;
            if (!st.DiskHash.TryGetValue(path, out h))
            {
                h = HashHex(File.ReadAllBytes(path));
                st.DiskHash[path] = h;
            }
            return h;
        }

        static string LinkPart(string text)
        {
            return Uri.EscapeDataString(text).Replace("(", "%28").Replace(")", "%29").Replace("'", "%27").Replace("!", "%21").Replace("*", "%2A");
        }

        string FormatLink(string name)
        {
            return folderLink + "/" + LinkPart(name);
        }

        void AddNameRecord(string name, string key, string sourceUrl, string hash)
        {
            st.NameOwner[name] = key;
            if (!string.IsNullOrEmpty(sourceUrl)) st.UrlToName[sourceUrl] = name;
            if (!st.HashToName.ContainsKey(hash)) st.HashToName[hash] = name;
        }

        // The link for one file's bytes. An existing file of the same type is linked. A missing one is written into [name]_files.
        string GetFileLink(byte[] bytes, string ext, string sourceUrl)
        {
            string hash = HashHex(bytes);
            string key = "sha1:" + hash, found;
            if (!string.IsNullOrEmpty(sourceUrl))
            {
                key = "url:" + sourceUrl;
                if (st.UrlToName.TryGetValue(sourceUrl, out found)) return FormatLink(found);
            }
            else if (st.HashToName.TryGetValue(hash, out found)) return FormatLink(found);

            string orig = string.IsNullOrEmpty(sourceUrl) ? null : NameFromUrl(sourceUrl);
            string bas = "embedded", useExt = ext;
            if (orig != null)
            {
                string owner;
                st.NameOwner.TryGetValue(orig, out owner);
                string oext = Path.GetExtension(orig).TrimStart('.');
                bool sameType = ext == "bin" || ExtFamily(oext) == ExtFamily(ext);
                if (sameType && File.Exists(Path.Combine(filesDir, orig)) && (owner == null || owner == key))
                {
                    AddNameRecord(orig, key, sourceUrl, hash);
                    return FormatLink(orig);
                }
                if (oext.Length > 0 && ExtFamily(oext) == ExtFamily(ext)) { bas = Path.GetFileNameWithoutExtension(orig); useExt = oext; }
                else if (oext.Length > 0 && (RxImageExt.IsMatch("." + oext) || SubExt.ContainsValue(oext.ToLowerInvariant()) || VideoTypes.ContainsKey(oext.ToLowerInvariant()))) bas = Path.GetFileNameWithoutExtension(orig);
                else bas = orig;
                if (bas.Length == 0) bas = "file";
            }
            for (int k = 1; k <= 9999; k++)
            {
                string cand;
                if (orig != null) cand = k == 1 ? bas + "." + useExt : bas + "_" + k + "." + useExt;
                else cand = "embedded_" + k.ToString("D3") + "." + ext;
                string owner;
                if (st.NameOwner.TryGetValue(cand, out owner))
                {
                    if (owner == key) return FormatLink(cand);
                    continue;
                }
                string full = Path.Combine(filesDir, cand);
                if (File.Exists(full))
                {
                    if (DiskHash(full) == hash)
                    {
                        AddNameRecord(cand, key, sourceUrl, hash);
                        return FormatLink(cand);
                    }
                    continue;
                }
                Directory.CreateDirectory(filesDir);
                File.WriteAllBytes(full, bytes);
                st.DiskHash[full] = hash;
                AddNameRecord(cand, key, sourceUrl, hash);
                c.Written++;
                return FormatLink(cand);
            }
            return null;
        }

        // ---- Embedded data -----------------------------------------------------

        // Decodes one data: value, base64 or text. Returns null when the data cannot be read.
        static byte[] DataBytes(string uri, bool htmlDecode, out string ext)
        {
            ext = null;
            Match m = RxDataUri.Match(uri);
            if (!m.Success) return null;
            string payload = m.Groups["payload"].Value;
            if (htmlDecode) payload = WebUtility.HtmlDecode(payload);
            bool isBase64 = false;
            foreach (string p in m.Groups["params"].Value.Split(';')) if (p.Trim().Equals("base64", StringComparison.OrdinalIgnoreCase)) isBase64 = true;
            byte[] bytes;
            try
            {
                if (isBase64)
                {
                    if (payload.IndexOf('%') >= 0) payload = Uri.UnescapeDataString(payload);
                    payload = RxWs.Replace(payload, "");
                    while (payload.Length % 4 != 0) payload += "=";
                    bytes = Convert.FromBase64String(payload);
                }
                else bytes = Encoding.UTF8.GetBytes(Uri.UnescapeDataString(payload));
            }
            catch (Exception) { return null; }
            if (bytes.Length == 0) return null;
            ext = ExtForMime(m.Groups["type"].Value, m.Groups["sub"].Value);
            return bytes;
        }

        string ConvertOneUri(string uri, bool htmlDecode, string sourceUrl)
        {
            string ext;
            byte[] bytes = DataBytes(uri, htmlDecode, out ext);
            if (bytes == null) { c.Bad++; return null; }
            string link = GetFileLink(bytes, ext, sourceUrl);
            if (link == null) { c.Bad++; return null; }
            c.Embedded++;
            return link;
        }

        string ConvertCssData(string css, bool htmlDecode)
        {
            if (!RxDataAny.IsMatch(css)) return css;
            cssHtmlDecode = htmlDecode;
            return RxCssData.Replace(css, CssDataMatch);
        }

        string CssDataMatch(Match m)
        {
            string src = null;
            if (m.Groups["orig"].Success && NameFromUrl(m.Groups["orig"].Value) != null) src = m.Groups["orig"].Value.Trim();
            foreach (string g in new[] { "dq", "sq", "eq", "bare" })
            {
                if (!m.Groups[g].Success) continue;
                string link = ConvertOneUri(m.Groups[g].Value, cssHtmlDecode, src);
                return link == null ? m.Value : "url(" + link + ")";
            }
            return m.Value;
        }

        // A srcset value's candidate URLs, with each URL's position in the value.
        static List<Cand> SplitSrcset(string s)
        {
            var list = new List<Cand>();
            int i = 0, n = s.Length;
            while (i < n)
            {
                while (i < n && (char.IsWhiteSpace(s[i]) || s[i] == ',')) i++;
                if (i >= n) break;
                int start = i;
                while (i < n && !char.IsWhiteSpace(s[i])) i++;
                string url = s.Substring(start, i - start);
                bool ended = false;
                while (url.EndsWith(",")) { url = url.Substring(0, url.Length - 1); ended = true; }
                var cd = new Cand();
                cd.Start = start;
                cd.Length = url.Length;
                cd.Url = url;
                list.Add(cd);
                if (!ended) while (i < n && s[i] != ',') i++;
            }
            return list;
        }

        static string SetSrcsetLinks(string value, List<Cand> cands, Dictionary<int, string> links)
        {
            for (int i = cands.Count - 1; i >= 0; i--)
            {
                string link;
                if (!links.TryGetValue(i, out link)) continue;
                value = value.Substring(0, cands[i].Start) + link + value.Substring(cands[i].Start + cands[i].Length);
            }
            return value;
        }

        string ConvertSrcsetData(Attr at, List<Attr> attrs)
        {
            List<Cand> cands = SplitSrcset(at.Value);
            Attr nameAttr = null;
            foreach (string n in SrcsetNameAttrs)
            {
                foreach (Attr a in attrs) if (a.Name == n && !a.Used && a.Value != null) { nameAttr = a; break; }
                if (nameAttr != null) break;
            }
            List<Cand> names = null;
            if (nameAttr != null)
            {
                List<Cand> nc = SplitSrcset(nameAttr.Value);
                if (nc.Count == cands.Count) names = nc;
            }
            var links = new Dictionary<int, string>();
            bool usedName = false;
            for (int i = 0; i < cands.Count; i++)
            {
                if (!RxDataStart.IsMatch(cands[i].Url)) continue;
                string src = null;
                if (names != null && NameFromUrl(names[i].Url) != null) src = names[i].Url;
                string link = ConvertOneUri(cands[i].Url, true, src);
                if (link == null) continue;
                if (src != null) usedName = true;
                links[i] = link;
            }
            if (usedName) { nameAttr.Used = true; nameAttr.Remove = true; }
            return SetSrcsetLinks(at.Value, cands, links);
        }

        string DataTag(Match m)
        {
            if (!RxDataAny.IsMatch(m.Value)) return m.Value;
            List<Attr> attrs = ReadAttrs(m.Groups["attrs"].Value);
            foreach (Attr at in attrs)
            {
                if (at.Value == null || !RxDataAny.IsMatch(at.Value)) continue;
                string nv;
                if (Has(SrcsetAttrs, at.Name)) nv = ConvertSrcsetData(at, attrs);
                else if (at.Name == "style") nv = ConvertCssData(at.Value, true);
                else if (RxDataStart.IsMatch(at.Value))
                {
                    Attr srcAttr = FindNameSource(attrs, at);
                    nv = ConvertOneUri(at.Value, true, srcAttr == null ? null : srcAttr.Value);
                    if (nv == null)
                    {
                        if (srcAttr != null) srcAttr.Used = false;
                        continue;
                    }
                    if (srcAttr != null) srcAttr.Remove = true;
                }
                else continue;
                if (nv != at.Value) at.NewValue = nv;
            }
            return WriteTag(m, attrs);
        }

        string DataStyle(Match m)
        {
            string body = m.Groups["body"].Value;
            if (!RxDataAny.IsMatch(body)) return m.Value;
            return m.Groups["open"].Value + ConvertCssData(body, false) + m.Groups["close"].Value;
        }

        // ---- Web fonts ---------------------------------------------------------

        static byte[] WebBytes(string url)
        {
            string u = WebUtility.HtmlDecode(url).Trim();
            if (u.StartsWith("//")) u = "https:" + u;
            try
            {
                var req = (HttpWebRequest)WebRequest.Create(u);
                req.UserAgent = UserAgent;
                req.Timeout = 30000;
                req.ReadWriteTimeout = 30000;
                req.AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate;
                using (var resp = (HttpWebResponse)req.GetResponse())
                using (Stream rs = resp.GetResponseStream())
                using (var ms = new MemoryStream())
                {
                    rs.CopyTo(ms);
                    byte[] b = ms.ToArray();
                    return b.Length == 0 ? null : b;
                }
            }
            catch (Exception) { return null; }
        }

        string WebFontLink(string url)
        {
            string name = NameFromUrl(url);
            if (name == null) return null;
            if (File.Exists(Path.Combine(filesDir, name))) return FormatLink(name);
            if (failedUrls.Contains(url)) { c.FontFail++; return null; }
            Console.WriteLine("      Downloading font: " + name);
            byte[] bytes = WebBytes(url);
            if (bytes == null) { failedUrls.Add(url); c.FontFail++; return null; }
            string ext = Path.GetExtension(name).TrimStart('.');
            if (ext.Length == 0) ext = "bin";
            string link = GetFileLink(bytes, ext, url);
            if (link != null) c.FontDl++;
            return link;
        }

        string FontUrl(Match m)
        {
            string link = WebFontLink(m.Groups["u"].Value);
            return link == null ? m.Value : "url(" + link + ")";
        }

        string FontFace(Match m)
        {
            return RxCssHttp.Replace(m.Value, FontUrl);
        }

        string FontStyle(Match m)
        {
            string body = m.Groups["body"].Value;
            if (body.IndexOf("@font-face", StringComparison.OrdinalIgnoreCase) < 0) return m.Value;
            return m.Groups["open"].Value + RxFontFace.Replace(body, FontFace) + m.Groups["close"].Value;
        }

        // ---- Web links to local files ------------------------------------------

        string LocalLink(string url)
        {
            string name = NameFromUrl(url);
            if (name == null || !File.Exists(Path.Combine(filesDir, name))) return null;
            c.Localized++;
            return FormatLink(name);
        }

        string CssLocalMatch(Match m)
        {
            string link = LocalLink(m.Groups["u"].Value);
            return link == null ? m.Value : "url(" + link + ")";
        }

        string CssLocal(string css)
        {
            if (!RxHttpHint.IsMatch(css)) return css;
            return RxCssHttp.Replace(css, CssLocalMatch);
        }

        string LocalTag(Match m)
        {
            if (!RxHttpHint.IsMatch(m.Value)) return m.Value;
            List<Attr> attrs = ReadAttrs(m.Groups["attrs"].Value);
            foreach (Attr at in attrs)
            {
                if (at.Value == null) continue;
                string nv = null;
                if (Has(SrcsetAttrs, at.Name))
                {
                    List<Cand> cands = SplitSrcset(at.Value);
                    var links = new Dictionary<int, string>();
                    for (int i = 0; i < cands.Count; i++)
                    {
                        if (!RxHttp.IsMatch(cands[i].Url)) continue;
                        string l = LocalLink(cands[i].Url);
                        if (l != null) links[i] = l;
                    }
                    if (links.Count > 0) nv = SetSrcsetLinks(at.Value, cands, links);
                }
                else if (at.Name == "style") nv = CssLocal(at.Value);
                else if (RxHttp.IsMatch(at.Value)) nv = LocalLink(at.Value);
                if (nv != null && nv != at.Value) at.NewValue = nv;
            }
            return WriteTag(m, attrs);
        }

        string LocalStyle(Match m)
        {
            return m.Groups["open"].Value + CssLocal(m.Groups["body"].Value) + m.Groups["close"].Value;
        }

        // ---- Style blocks into style.css ---------------------------------------

        static void CssLine(StringBuilder outp, string line, int depth, string newline)
        {
            outp.Append(' ', 3 * depth).Append(line).Append(newline);
        }

        // One rule or declaration per line, 3 spaces per nesting level.
        static string FormatCss(string css, string newline)
        {
            var outp = new StringBuilder();
            var buf = new StringBuilder();
            int depth = 0, paren = 0;
            foreach (Match t in RxCssTok.Matches(css))
            {
                string v = t.Value;
                if (paren == 0 && v == "{")
                {
                    CssLine(outp, buf.ToString().Trim() + " {", depth, newline);
                    buf.Clear();
                    depth++;
                    continue;
                }
                if (paren == 0 && v == "}")
                {
                    string d = buf.ToString().Trim();
                    if (d.Length > 0)
                    {
                        if (!d.EndsWith(";")) d += ";";
                        CssLine(outp, d, depth, newline);
                    }
                    buf.Clear();
                    if (depth > 0) depth--;
                    CssLine(outp, "}", depth, newline);
                    continue;
                }
                if (paren == 0 && v == ";")
                {
                    string d = buf.ToString().Trim();
                    if (d.Length > 0) CssLine(outp, d + ";", depth, newline);
                    buf.Clear();
                    continue;
                }
                if (v.StartsWith("/*"))
                {
                    if (buf.ToString().Trim().Length == 0) { CssLine(outp, v, depth, newline); buf.Clear(); }
                    else buf.Append(v);
                    continue;
                }
                // Strings and backslash escapes are copied exactly. An escaped quote is not the start of a string.
                if (v[0] == '"' || v[0] == '\'' || v[0] == '\\' || v == "{" || v == "}" || v == ";")
                {
                    buf.Append(v);
                    continue;
                }
                foreach (char ch in v)
                {
                    if (ch == '(') paren++;
                    else if (ch == ')' && paren > 0) paren--;
                }
                buf.Append(RxWs.Replace(v, " "));
            }
            string last = buf.ToString().Trim();
            if (last.Length > 0) CssLine(outp, last, depth, newline);
            return outp.ToString();
        }

        // A link that was relative to the page becomes relative to [name]_files, where style.css lives.
        string CssRef(string reference)
        {
            string t = reference.Trim();
            if (t.Length == 0 || RxCssLocalRef.IsMatch(t)) return reference;
            string prefix = folderLink + "/";
            if (t.StartsWith(prefix, StringComparison.OrdinalIgnoreCase)) return t.Substring(prefix.Length);
            return "../" + t;
        }

        string CssRefMatch(Match m)
        {
            string q = m.Groups["q"].Value;
            return "url(" + q + CssRef(m.Groups["u"].Value) + q + ")";
        }

        string CssImportMatch(Match m)
        {
            string q = m.Groups["q"].Value;
            return "@import " + q + CssRef(m.Groups["u"].Value) + q;
        }

        string SaveCssFile(string css)
        {
            byte[] bytes = new UTF8Encoding(false).GetBytes(css);
            string hash = HashHex(bytes), key = "sha1:" + hash;
            for (int k = 1; k <= 999; k++)
            {
                string cand = k == 1 ? "style.css" : "style_" + k + ".css";
                string owner;
                if (st.NameOwner.TryGetValue(cand, out owner) && owner != key) continue;
                string full = Path.Combine(filesDir, cand);
                if (File.Exists(full))
                {
                    if (DiskHash(full) == hash) { st.NameOwner[cand] = key; return FormatLink(cand); }
                    continue;
                }
                Directory.CreateDirectory(filesDir);
                File.WriteAllBytes(full, bytes);
                st.DiskHash[full] = hash;
                st.NameOwner[cand] = key;
                c.CssFiles++;
                return FormatLink(cand);
            }
            return null;
        }

        // Merges the page's style blocks into one style.css in page order. Blocks inside template or svg stay, because their
        // rules only apply there. Blocks defining custom properties that hold url() stay, because browsers do not agree on
        // which folder such a url() is relative to.
        string MergeStyles(string text)
        {
            var ranges = new List<int[]>();
            foreach (Match p in RxProtect.Matches(text)) ranges.Add(new[] { p.Index, p.Index + p.Length });
            var blocks = new List<Match>();
            foreach (Match m in RxStyleBlock.Matches(text))
            {
                bool inside = false;
                foreach (int[] r in ranges) if (m.Index > r[0] && m.Index < r[1]) { inside = true; break; }
                if (inside || RxCustomPropUrl.IsMatch(m.Groups["body"].Value)) continue;
                blocks.Add(m);
            }
            if (blocks.Count == 0) return text;
            var css = new StringBuilder();
            foreach (Match m in blocks)
            {
                string body = RxCssAnyUrl.Replace(m.Groups["body"].Value, CssRefMatch);
                body = RxCssImport.Replace(body, CssImportMatch);
                string media = AttrValue(ReadAttrs(m.Groups["open"].Value), "media").Trim();
                if (media.Length > 0 && !media.Equals("all", StringComparison.OrdinalIgnoreCase)) body = "@media " + media + "{" + body + "}";
                css.Append(body).Append('\n');
            }
            string link = SaveCssFile(FormatCss(css.ToString(), "\r\n"));
            if (link == null) return text;
            var sb = new StringBuilder();
            int pos = 0;
            for (int i = 0; i < blocks.Count; i++)
            {
                Match m = blocks[i];
                sb.Append(text, pos, m.Index - pos);
                if (i == 0) sb.Append("<link rel=stylesheet href=\"" + link + "\">");
                pos = m.Index + m.Length;
            }
            sb.Append(text, pos, text.Length - pos);
            c.StyleBlocks = blocks.Count;
            return sb.ToString();
        }

        // ---- Pretty-print ------------------------------------------------------

        static void AddBreak(StringBuilder sb, int depth, string newline)
        {
            int len = sb.Length;
            while (len > 0 && (sb[len - 1] == ' ' || sb[len - 1] == '\t')) len--;
            sb.Length = len;
            if (len > 0) sb.Append(newline);
            sb.Append(' ', 3 * depth);
        }

        static void CloseTo(List<string> stack, string[] names, string[] barriers)
        {
            for (int i = stack.Count - 1; i >= 0; i--)
            {
                if (Has(names, stack[i])) { stack.RemoveRange(i, stack.Count - i); return; }
                if (Has(barriers, stack[i])) return;
            }
        }

        // The end tags a browser would add on its own when this tag opens.
        static void CloseImplied(List<string> stack, string name)
        {
            if (PCloser.Contains(name) && stack.Count > 0 && stack[stack.Count - 1] == "p") stack.RemoveAt(stack.Count - 1);
            if (name == "li") CloseTo(stack, new[] { "li" }, new[] { "ul", "ol", "menu" });
            else if (name == "dt" || name == "dd") CloseTo(stack, new[] { "dt", "dd" }, new[] { "dl" });
            else if (name == "tr") CloseTo(stack, new[] { "tr" }, new[] { "table", "tbody", "thead", "tfoot" });
            else if (name == "td" || name == "th") CloseTo(stack, new[] { "td", "th" }, new[] { "tr", "table" });
            else if (name == "tbody" || name == "thead" || name == "tfoot") CloseTo(stack, new[] { "tbody", "thead", "tfoot" }, new[] { "table" });
            else if (name == "option") CloseTo(stack, new[] { "option" }, new[] { "select", "datalist", "optgroup" });
            else if (name == "optgroup") CloseTo(stack, new[] { "optgroup", "option" }, new[] { "select" });
            else if (name == "body") CloseTo(stack, new[] { "head" }, new[] { "html" });
        }

        static string TrimWs(string s, bool start, bool end)
        {
            int a = 0, b = s.Length;
            if (start) while (a < b && IsWs(s[a])) a++;
            if (end) while (b > a && IsWs(s[b - 1])) b--;
            return s.Substring(a, b - a);
        }

        // A line break between > and < unless both tags sit inside a line of text, 3 spaces per nesting level.
        // The content of pre, textarea and style is copied exactly.
        string FormatHtml(string text, string newline)
        {
            var sb = new StringBuilder(text.Length + 4096);
            var stack = new List<string>();
            int pos = 0;
            string prev = "start", pendingWs = null, prevOpen = "";
            bool prevInline = false, pendingNl = false;
            Match m = RxToken.Match(text, 0);
            while (true)
            {
                int next = m.Success ? m.Index : text.Length;
                if (next > pos)
                {
                    string seg = text.Substring(pos, next - pos);
                    if (RxWsOnly.IsMatch(seg)) pendingWs = seg;
                    else
                    {
                        string[] parts = RxNewline.Split(seg);
                        int last = parts.Length - 1;
                        for (int i = 0; i <= last; i++)
                        {
                            string p = parts[i];
                            if (i == 0)
                            {
                                p = TrimWs(p, sb.Length == 0, last > 0);
                                sb.Append(p);
                                continue;
                            }
                            p = TrimWs(p, true, i < last);
                            if (TrimWs(p, true, true).Length == 0)
                            {
                                if (i == last) pendingNl = true;
                                continue;
                            }
                            AddBreak(sb, stack.Count, newline);
                            sb.Append(p);
                        }
                        prev = "text";
                        pendingWs = null;
                    }
                }
                if (!m.Success) break;

                Group tg = m.Groups["tn"];
                bool isClose = m.Groups["close"].Success;
                string name = "";
                int idx = -1, depth;
                bool curInline;
                if (tg.Success)
                {
                    name = tg.Value.ToLowerInvariant();
                    if (isClose)
                    {
                        idx = stack.LastIndexOf(name);
                        depth = idx >= 0 ? idx : stack.Count;
                    }
                    else
                    {
                        CloseImplied(stack, name);
                        depth = stack.Count;
                    }
                    curInline = InlineTags.Contains(name);
                }
                else
                {
                    depth = stack.Count;
                    curInline = false;
                }

                bool doBreak = false, space = false;
                if (prev == "text") doBreak = pendingNl;
                else if (prev != "start")
                {
                    if (prevInline && curInline)
                    {
                        if (pendingWs != null)
                        {
                            if (pendingWs.IndexOf('\n') >= 0 || pendingWs.IndexOf('\r') >= 0) doBreak = true; else space = true;
                        }
                    }
                    else doBreak = true;
                }
                // An element with nothing inside stays on one line, so CSS :empty still matches it.
                if (tg.Success && isClose && prev == "tag" && prevOpen == name && pendingWs == null) doBreak = false;
                if (doBreak) AddBreak(sb, depth, newline);
                else if (space) sb.Append(' ');
                pendingWs = null;
                pendingNl = false;

                sb.Append(m.Value);
                pos = m.Index + m.Length;
                if (tg.Success && !isClose && RawTags.Contains(name))
                {
                    Match em = RawEnd(name).Match(text, pos);
                    int endPos = em.Success ? em.Index + em.Length : text.Length;
                    sb.Append(text, pos, endPos - pos);
                    pos = endPos;
                }
                else if (tg.Success && isClose)
                {
                    if (idx >= 0) stack.RemoveRange(idx, stack.Count - idx);
                }
                else if (tg.Success && !VoidTags.Contains(name) && !m.Groups["self"].Success) stack.Add(name);
                prev = "tag";
                prevInline = curInline;
                prevOpen = (tg.Success && !isClose && !VoidTags.Contains(name) && !RawTags.Contains(name) && !m.Groups["self"].Success) ? name : "";
                m = RxToken.Match(text, pos);
            }
            return sb.ToString();
        }

        // Deletes blank lines and trailing spaces everywhere except inside pre and textarea.
        string RemoveBlankLines(string text)
        {
            string mark = GetMark(text + vttMark);
            if (mark == null) return text;
            keepList = new List<string>();
            keepMark = mark;
            string t = RxPreserve.Replace(text, KeepMatch);
            t = RxBlankLine.Replace(t, "");
            t = RxTrailingWs.Replace(t, "");
            if (keepList.Count > 0)
            {
                var rx = new Regex(Regex.Escape(mark) + "(\\d+)" + Regex.Escape(mark));
                t = rx.Replace(t, RestoreMatch);
            }
            return t;
        }

        string KeepMatch(Match m)
        {
            keepList.Add(m.Value);
            return keepMark + (keepList.Count - 1) + keepMark;
        }

        string RestoreMatch(Match m)
        {
            return keepList[int.Parse(m.Groups[1].Value)];
        }

        // ---- One page ----------------------------------------------------------

        // Runs every pass on one page's text and returns the new text. htmlPath locates the page's [name]_files folder.
        public string Process(string text, string htmlPath, Counters counters)
        {
            c = counters;
            nl = text.Contains("\r\n") ? "\r\n" : "\n";
            string baseName = Path.GetFileNameWithoutExtension(htmlPath);
            filesDir = Path.Combine(Path.GetDirectoryName(htmlPath), baseName + "_files");
            folderLink = LinkPart(baseName + "_files");
            if (!folders.TryGetValue(filesDir, out st))
            {
                st = new FolderState();
                folders[filesDir] = st;
            }
            vttMark = GetMark(text);
            vttList = new List<string>();
            Match hm = RxHtmlLang.Match(text);
            pageLang = hm.Success ? AttrValue(ReadAttrs(hm.Value), "lang").Trim() : "";

            // Rules for the page as SingleFile saved it.
            text = ApplyRules(text, "SAVED");
            // JavaScript, noscript, event attributes and script preloads.
            text = RemoveScripts(text);
            if (text.IndexOf("<noscript", StringComparison.OrdinalIgnoreCase) >= 0)
            {
                text = RxNoscriptDup.Replace(text, NoscriptDup);
                text = RxNoscript.Replace(text, NoscriptOther);
            }
            text = RxTag.Replace(text, JsTag);
            // Meta tags except the charset, and base tags.
            text = RxMetaBase.Replace(text, MetaTag);
            // Embedded data to files.
            if (RxDataAny.IsMatch(text))
            {
                text = RxStyleBlock.Replace(text, DataStyle);
                text = RxTag.Replace(text, DataTag);
            }
            // Web fonts.
            if (text.IndexOf("@font-face", StringComparison.OrdinalIgnoreCase) >= 0) text = RxStyleBlock.Replace(text, FontStyle);
            // Web links that have a local copy.
            text = RxStyleBlock.Replace(text, LocalStyle);
            text = RxTag.Replace(text, LocalTag);
            // Embedded videos, on any page.
            text = VideoPass(text);
            // Style blocks to style.css.
            text = MergeStyles(text);
            // Rules for the cleaned page.
            text = ApplyRules(text, "CLEANED");
            // Pretty-print and empty lines.
            text = FormatHtml(text, nl);
            text = RemoveBlankLines(text);
            // Subtitle text back in, exactly as it was, blank lines included.
            if (vttList.Count > 0)
            {
                var rx = new Regex(Regex.Escape(vttMark) + "(\\d+)" + Regex.Escape(vttMark));
                text = rx.Replace(text, RestoreVtt);
            }
            return text;
        }
    }
}
'@

# ---- Text encoding ---------------------------------------------------------

# Returns the file's encoding, its BOM bytes and where the text starts, so it is written back the same way.
function Get-TextEncoding([byte[]]$Bytes) {
    $n = $Bytes.Length
    if ($n -ge 3 -and $Bytes[0] -eq 0xEF -and $Bytes[1] -eq 0xBB -and $Bytes[2] -eq 0xBF) {
        return @{ Encoding = [System.Text.UTF8Encoding]::new($false); Preamble = [byte[]](0xEF, 0xBB, 0xBF); Offset = 3 }
    }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFF -and $Bytes[1] -eq 0xFE) {
        return @{ Encoding = [System.Text.UnicodeEncoding]::new($false, $false); Preamble = [byte[]](0xFF, 0xFE); Offset = 2 }
    }
    if ($n -ge 2 -and $Bytes[0] -eq 0xFE -and $Bytes[1] -eq 0xFF) {
        return @{ Encoding = [System.Text.UnicodeEncoding]::new($true, $false); Preamble = [byte[]](0xFE, 0xFF); Offset = 2 }
    }
    try {
        $strict = [System.Text.UTF8Encoding]::new($false, $true)
        [void]$strict.GetString($Bytes)
        return @{ Encoding = [System.Text.UTF8Encoding]::new($false); Preamble = [byte[]]@(); Offset = 0 }
    } catch {
        return @{ Encoding = [System.Text.Encoding]::GetEncoding(1252); Preamble = [byte[]]@(); Offset = 0 }
    }
}

# ---- .js files -------------------------------------------------------------

function Remove-JsFiles([string]$FilesDir) {
    $count = 0
    if (-not [System.IO.Directory]::Exists($FilesDir)) { return 0 }
    foreach ($f in @(Get-ChildItem -LiteralPath $FilesDir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -eq '.js' -or $_.Extension -eq '.mjs' })) {
        try {
            if (($f.Attributes -band [System.IO.FileAttributes]::ReadOnly) -ne 0) { $f.Attributes = [System.IO.FileAttributes]::Normal }
            [System.IO.File]::Delete($f.FullName)
            $count++
        } catch {
            Write-Host ('      Could not delete ' + $f.Name + ' - ' + $_.Exception.Message)
        }
    }
    return $count
}

# ---- One file --------------------------------------------------------------

$Total = @{ Files = 0; Changed = 0; Failed = 0; Rules = 0; Scripts = 0; Noscript = 0; JsAttrs = 0; Meta = 0; Embedded = 0; Written = 0; Bad = 0; FontDl = 0; FontFail = 0; Localized = 0; CssFiles = 0; Videos = 0; VideoSkipped = 0; Captions = 0; JsDeleted = 0; Missing = 0 }
$ExitCode = 0

function Invoke-HtmlFile([System.IO.FileInfo]$File, [string]$Prefix) {
    $Total.Files++
    $path = $File.FullName
    $rel = $path
    if ($path.StartsWith($Prefix, [System.StringComparison]::OrdinalIgnoreCase)) { $rel = $path.Substring($Prefix.Length) }
    try {
        $mtime = [System.IO.File]::GetLastWriteTimeUtc($path)
        $bytes = [System.IO.File]::ReadAllBytes($path)
        $enc = Get-TextEncoding $bytes
        $original = $enc.Encoding.GetString($bytes, $enc.Offset, $bytes.Length - $enc.Offset)

        $c = New-Object FredHtml.Counters
        $text = $Cleaner.Process($original, $path, $c)
        $filesDir = [System.IO.Path]::Combine($File.DirectoryName, [System.IO.Path]::GetFileNameWithoutExtension($File.Name) + '_files')
        $jsDeleted = Remove-JsFiles $filesDir

        $Total.Rules += $c.Rules
        $Total.Noscript += $c.Noscript
        $Total.JsAttrs += $c.JsAttrs
        $Total.Meta += $c.Meta
        $Total.Embedded += $c.Embedded
        $Total.Written += $c.Written
        $Total.Bad += $c.Bad
        $Total.FontDl += $c.FontDl
        $Total.FontFail += $c.FontFail
        $Total.Localized += $c.Localized
        $Total.CssFiles += $c.CssFiles
        $Total.Videos += $c.Videos
        $Total.VideoSkipped += $c.VideoSkipped
        $Total.Captions += $c.Captions
        $Total.JsDeleted += $jsDeleted

        if ($text -ceq $original) {
            if ($jsDeleted -gt 0) { Write-Host ('  Unchanged: ' + $rel + '  (' + $jsDeleted + ' .js file(s) deleted)') }
            return
        }

        $bak = $path + '.bak'
        $bakKept = [System.IO.File]::Exists($bak)
        if (-not $bakKept) { [System.IO.File]::Copy($path, $bak, $false) }

        $roCleared = $false
        $fa = [System.IO.File]::GetAttributes($path)
        if (([int]$fa -band [int][System.IO.FileAttributes]::ReadOnly) -ne 0) {
            [System.IO.File]::SetAttributes($path, [System.IO.FileAttributes]([int]$fa -band (-bnot [int][System.IO.FileAttributes]::ReadOnly)))
            $roCleared = $true
        }

        $body = $enc.Encoding.GetBytes($text)
        $out = New-Object byte[] ($enc.Preamble.Length + $body.Length)
        [System.Array]::Copy($enc.Preamble, 0, $out, 0, $enc.Preamble.Length)
        [System.Array]::Copy($body, 0, $out, $enc.Preamble.Length, $body.Length)
        [System.IO.File]::WriteAllBytes($path, $out)
        [System.IO.File]::SetLastWriteTimeUtc($path, $mtime)

        $Total.Changed++
        $Total.Scripts += $c.Scripts
        Write-Host ('  Changed: ' + $rel + '  (' + [math]::Round($bytes.Length / 1KB) + ' KB to ' + [math]::Round($out.Length / 1KB) + ' KB)')
        $parts = @()
        if ($c.Rules -gt 0) { $parts += ('' + $c.Rules + ' rule match(es)') }
        if ($c.Scripts -gt 0) { $parts += ('' + $c.Scripts + ' script block(s)') }
        if ($c.Noscript -gt 0) { $parts += ('' + $c.Noscript + ' noscript block(s)') }
        if ($c.JsAttrs -gt 0) { $parts += ('' + $c.JsAttrs + ' script attribute(s) or link(s)') }
        if ($c.Meta -gt 0) { $parts += ('' + $c.Meta + ' meta or base tag(s)') }
        if ($c.Embedded -gt 0) { $parts += ('' + $c.Embedded + ' embedded file(s) linked') }
        if ($c.Written -gt 0) { $parts += ('' + $c.Written + ' file(s) written') }
        if ($c.FontDl -gt 0) { $parts += ('' + $c.FontDl + ' font(s) downloaded') }
        if ($c.Localized -gt 0) { $parts += ('' + $c.Localized + ' web link(s) made local') }
        if ($c.StyleBlocks -gt 0) { $parts += ('' + $c.StyleBlocks + ' style block(s) moved to a .css file') }
        if ($c.Videos -gt 0) { $parts += ('' + $c.Videos + ' video player(s) replaced') }
        if ($c.Captions -gt 0) { $parts += ('' + $c.Captions + ' caption block(s) added') }
        if ($jsDeleted -gt 0) { $parts += ('' + $jsDeleted + ' .js file(s) deleted') }
        if ($parts.Count -gt 0) { Write-Host ('      ' + ($parts -join ', ')) }
        if ($c.ScriptOpen) { Write-Host '      A script block had no closing tag. It was removed to the end of the file.' }
        if ($c.Bad -gt 0) { Write-Host ('      ' + $c.Bad + ' embedded file(s) could not be decoded and were left in the page.') }
        if ($c.FontFail -gt 0) { Write-Host ('      ' + $c.FontFail + ' web font(s) could not be downloaded. Their links were left as they were.') }
        if ($c.VideoSkipped -gt 0) { Write-Host ('      ' + $c.VideoSkipped + ' video player(s) matched a VIDEO rule but had no video file, so they were left as they were.') }
        if ($roCleared) { Write-Host '      The read-only flag was cleared.' }
        if ($bakKept) { Write-Host '      An older .bak already existed. It was kept, not replaced.' }
    } catch {
        $Total.Failed++
        $script:ExitCode = 1
        Write-Host ('  ERROR: ' + $rel + ' - ' + $_.Exception.Message)
    }
}

# ---- Main ------------------------------------------------------------------

if (-not [System.IO.File]::Exists($RootsFile)) {
    Write-Host '  ERROR: The list of items to process was not found.'
    exit 1
}
New-RulesFile $RulesFile
try {
    Add-Type -TypeDefinition $CSharp -Language CSharp
} catch {
    Write-Host '  ERROR: The C# part could not be compiled.'
    Write-Host ('  ' + $_.Exception.Message)
    exit 1
}
$Cleaner = New-Object FredHtml.Cleaner -ArgumentList $RulesFile
foreach ($w in $Cleaner.Warnings) { Write-Host ('  WARNING: ' + $w) }

foreach ($line in [System.IO.File]::ReadAllLines($RootsFile, [System.Text.Encoding]::UTF8)) {
    $root = $line.Trim().Trim('"').Trim()
    if ($root -eq '') { continue }
    Write-Host ''
    if ([System.IO.Directory]::Exists($root)) {
        Write-Host ('  Folder: ' + $root)
        $gciErr = $null
        $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue -ErrorVariable gciErr |
            Where-Object { $_.Extension -eq '.htm' -or $_.Extension -eq '.html' } | Sort-Object FullName)
        if ($gciErr) {
            Write-Host ('  WARNING: ' + $gciErr.Count + ' item(s) in this folder could not be read.')
            $ExitCode = 1
        }
        if ($files.Count -eq 0) { Write-Host '  No .htm or .html files found.'; continue }
        $prefix = $root.TrimEnd('\') + '\'
        foreach ($f in $files) { Invoke-HtmlFile $f $prefix }
    } elseif ([System.IO.File]::Exists($root)) {
        $fi = [System.IO.FileInfo]::new($root)
        Write-Host ('  File: ' + $root)
        if ($fi.Extension -eq '.htm' -or $fi.Extension -eq '.html') {
            Invoke-HtmlFile $fi ($fi.DirectoryName.TrimEnd('\') + '\')
        } else {
            Write-Host '  Skipped. Only .htm and .html files are processed.'
        }
    } else {
        Write-Host ('  NOT FOUND: ' + $root)
        $Total.Missing++
        $ExitCode = 1
    }
}

Write-Host ''
Write-Host '  ------------------------------------------------------------'
Write-Host ('  HTML files checked:            ' + $Total.Files)
Write-Host ('  Files changed:                 ' + $Total.Changed)
Write-Host ('  Rule matches:                  ' + $Total.Rules)
Write-Host ('  Script blocks removed:         ' + $Total.Scripts)
Write-Host ('  Noscript blocks handled:       ' + $Total.Noscript)
Write-Host ('  Script attributes and links:   ' + $Total.JsAttrs)
Write-Host ('  Meta and base tags removed:    ' + $Total.Meta)
Write-Host ('  Embedded files linked:         ' + $Total.Embedded)
Write-Host ('  Files written:                 ' + $Total.Written)
Write-Host ('  Fonts downloaded:              ' + $Total.FontDl)
Write-Host ('  Web links made local:          ' + $Total.Localized)
Write-Host ('  .css files written:            ' + $Total.CssFiles)
Write-Host ('  Video players replaced:        ' + $Total.Videos)
Write-Host ('  Caption blocks added:          ' + $Total.Captions)
Write-Host ('  .js files deleted:             ' + $Total.JsDeleted)
if ($Total.Bad -gt 0) { Write-Host ('  Embedded files left in place:  ' + $Total.Bad) }
if ($Total.FontFail -gt 0) { Write-Host ('  Font downloads failed:         ' + $Total.FontFail) }
if ($Total.VideoSkipped -gt 0) { Write-Host ('  Video players left as they were: ' + $Total.VideoSkipped) }
if ($Total.Missing -gt 0) { Write-Host ('  Items not found:               ' + $Total.Missing) }
if ($Total.Failed -gt 0) { Write-Host ('  Files with errors:             ' + $Total.Failed) }
Write-Host '  ------------------------------------------------------------'
exit $ExitCode
###PS1_END###
