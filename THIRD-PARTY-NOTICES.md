# Third-party notices

## Manners (MIT License)

Kraken Buff Acknowledgement 2.5.0 and later include material from **Manners** by
Sacha ([github.com/fpsacha/Manners](https://github.com/fpsacha/Manners),
[CurseForge](https://www.curseforge.com/wow/addons/manners)), version 1.11.3:

- The English lines of its "In character" phrase set (its `Phrases.lua`), extracted
  into `Lines.lua` by `tools/extract_manners.py` and `tools/gen_lines.py`. Only the
  peoples, classes and buffs on WoW Forever are kept.
- The weighted line pick in `Voice.lua` (pool weights, the spread cap and the
  memory of recent lines), adapted from its `RP.Pick`.
- The way the buff-back button is set up on WoW Forever in `Return.lua`: a
  `SecureActionButtonTemplate` registered for `AnyDown` with `pressAndHoldAction`,
  and a `/target` + `/cast` + `/targetlasttarget` macro. This is Manners' approach,
  reimplemented here.

Those parts are used under Manners' license, reproduced in full:

```
MIT License

Copyright (c) 2026 Sacha

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

KBA's own code and lines (including the Skyborne lines and the Hunter and Rogue
thank-yous in `tools/gen_lines.py`) remain under this repository's
[LICENSE](LICENSE).
