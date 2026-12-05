# Flip Coin demo (UI Moments)

Local interactive demo for the **Flip Coin** day/night switch used by Kutub
Official Studio (`lib/presentation/widgets/flip_coin_theme_switch.dart`).

## Run

```bash
cd /path/to/Contacts.m
python3 -m http.server 5173 --bind 0.0.0.0
```

Open <http://localhost:5173/demo/index.html> for the framed demo, or the
verbatim page at <http://localhost:5173/demo/ui-moments-color.html#flip-coin>.

## Verify the state changes

1. Tap/click the coin → it tosses, rotates on Y and lands on the sun (light) or moon (dark).
2. While the coin is airborne the shadow shrinks and fades, then returns on landing.
3. Press `Tab` → the coin receives a visible focus ring; `Enter`/`Space` flips it.
4. Touch devices: a tap flips; the layout stays inside `min(100%, 420px)`.
5. Enable "reduce motion" in the OS → the coin swaps instantly without tossing.

## Provenance

Source: [UI Moments · gallery/originals/color.html](https://github.com/guanmo-ai/ui-moments/blob/main/gallery/originals/color.html)
Licensed under the MIT License (see `LICENSE-ui-moments.txt`), © 2026 guanmo-ai.
`ui-moments-color.html` is a verbatim copy with only the asset paths rewritten
to the flat `demo/` layout, plus `data-single` so the flip coin is the focus.
The other moments (hue orbit, pull cord lamp) are retained untouched.
