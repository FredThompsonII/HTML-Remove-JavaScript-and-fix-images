# HTML - Remove JavaScript and fix images

A Windows batch file that shrinks web pages saved with [SingleFile](https://github.com/gildas-lormeau/SingleFile).
It removes unwanted code blocks and converts each page back to the classic file-and-folder format: the page plus a
`[name]_files` folder holding its images, fonts, styles and media.

SingleFile packs everything into one .html file. Images, fonts and SVG are stored as Base64 text, which is about a third
larger than the files themselves. Most saved pages also carry hundreds of scripts that do nothing once the page is on
disk. This tool takes all of that back out.

This is a specialized tool, not a simple all-in-one tool. I'm open to suggestions but not extensive help.

Results on three saved course pages:

| Page    | Before   | After  |
|---------|----------|--------|
| Page 1  | 1,631 KB | 103 KB |
| Page 2  | 1,075 KB | 88 KB  |
| Page 3  | 5,611 KB | 347 KB |

The "after" size is the page alone. Its images and fonts are now separate files in `[name]_files`.

## What it does

Each page goes through these passes, in order:

1. Custom rules for the page as SingleFile saved it.
2. All JavaScript is removed: script blocks, `on...` event attributes, `javascript:` links and script preloads.
   A `<noscript>` image that duplicates the page image is reduced to one copy. "Enable JavaScript" messages are deleted.
3. All `<meta>` tags except the charset tag are removed, along with `<base>`.
4. Embedded files (images, SVG, fonts, any data type) are written to `[name]_files` and linked there. Each file gets
   its original name when the page records one.
5. Web fonts are downloaded to `[name]_files`.
6. Web links to files that now have a local copy are pointed at that copy.
7. Embedded videos become plain HTML5 players pointing at `[name]_files` (see below).
8. All style blocks are merged into one pretty-printed `[name]_files\style.css`.
9. Custom rules for the cleaned page.
10. The HTML is pretty-printed at 3 spaces per level, and empty lines are removed.
11. `.js` and `.mjs` files in `[name]_files` are deleted.

## Custom filtering and replacement

`HTML - Remove JavaScript and fix images.txt` sits beside the batch file. It holds your own rules for text blocks and
page elements. It's created with starter rules the first time the batch runs.

| Rule      | What it does                                                                                  |
|-----------|-----------------------------------------------------------------------------------------------|
| `REMOVE`  | Deletes everything from the `START` text through the `END` text.                              |
| `ELEMENT` | Deletes a whole element, from its opening tag through its own closing tag. Nested tags are counted. |
| `REPLACE` | Swaps every copy of the `OLD` text for the `NEW` text. An empty `NEW` deletes it.             |
| `VIDEO`   | Replaces everything inside an element with a plain HTML5 video player built from the player inside it. |

Each rule can be limited by two settings:

- `URL=` limits the rule to pages saved from matching addresses. `*` matches any run of characters and `?` matches
  exactly one. SingleFile records each page's address in a comment at the top of the file.
- `RUN=` picks the stages the rule runs in: `SAVED` (the page as SingleFile wrote it) and `CLEANED` (the page after
  cleanup, before pretty-printing). `BROWSING` and `SAVING` are reserved for planned browser userscripts. A rule with
  no `RUN=` line runs at every stage.

Several `START=` lines match pieces that follow each other with only spaces or line breaks between them. This
lets a rule target one element by the elements around it. The rules file header explains every detail.

Example:

```
ELEMENT
URL=https://example.org/*
START=<div id=onetrust-consent-sdk
```

## Videos and subtitles

SingleFile can't save most videos. They have to be downloaded separately.

Every embedded video becomes a plain HTML5 player, whether or not its files are there yet:

- The player points at the video and its poster image in `[name]_files`, under the file names the page uses for
  them. Its size, autoplay, loop and muted settings are kept.
- The video and poster files can be added to `[name]_files` after the batch runs. The page already points at them.
- Subtitles go beside the video as `[video name].vtt` or `[video name].en.vtt`. Their text is stored in the page
  itself, so a .vtt added after the batch runs needs one more run of the batch on that HTML file. The subtitles are
  then set to show.
- Links to video files stay plain links. They don't get a player.
- Video saved as a `blob:` address (streaming video) isn't supported. It's left as it is.

The subtitle text sits in a `<script type="text/vtt">` block after the video. A small loader script after it turns
that text into the video's subtitle track. Chrome blocks a separate .vtt file on a page opened from disk, but it
accepts this. These two scripts are the only ones JavaScript removal keeps. The .vtt file stays in the folder.

A site's own player usually leaves dead control buttons and overlays around the video. Use site rules to delete them:
`ELEMENT` rules, or a `VIDEO` rule that replaces the whole player.

## Usage

1. Put `HTML - Remove JavaScript and fix images.bat` and its .txt rules file in the same folder.
2. Drop folders or .htm/.html files on the batch file. Folders are searched with all their subfolders.
3. Or run the batch file and drag items into its window, one at a time. Type `Q`, `EXIT` or `QUIT` to quit.

The batch file can be run again on pages it has already cleaned. A second run with nothing new to do leaves them
unchanged.

## Requirements

- Windows 10 or 11.
- Windows PowerShell 5.1 and .NET Framework 4.x, both built into Windows. The text work is C# compiled in memory each
  time the batch runs. Nothing is installed.
- Internet access, only for downloading web fonts.

## What it changes on disk

- Each HTML file is rewritten in place, in its original text encoding. It keeps its Modified date.
- Each changed file is first copied to `name.html.bak`. An existing .bak is never overwritten.
- A read-only HTML file has the flag cleared so it can be changed.
- Files are written into `[name]_files`. `.js` and `.mjs` files there are deleted. Deleted .js files can't be
  recovered.
- Its helper script is written to a `- Data` folder beside the batch file and deleted when you quit with `Q`, `EXIT`
  or `QUIT`.

To undo a page, delete the changed file and rename its .bak back to the original name.

## Licensing

MIT license. See [LICENSE](LICENSE).

Copyright (c) 2026 Fred Thompson. MIT license.

[![Buy Me a Coffee at ko-fi.com](https://storage.ko-fi.com/cdn/kofi2.png?v=3)](https://ko-fi.com/frugalfreddy)
[![GitHub](https://img.shields.io/badge/GitHub-FredThompsonII-24292e?logo=github)](https://github.com/FredThompsonII?tab=repositories)
