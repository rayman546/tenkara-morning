# NPC Chat Enter to Submit (2026-12-18)

From Topher playtest note `2026-12-18_133539` (`town`, NPC chat): typing a question in `AskPanel` and clicking `AskButton` submits it, but pressing Enter in `QuestionInput` does nothing.

## Rule
- In `game/ui/ask_panel.gd` `_ready()`: connect `_input.text_submitted` to `submit_question`.
- Empty or whitespace-only input is ignored (same guard as `AskButton` / `submit_question`).
- Submitting via Enter clears or retains the input the same way clicking `AskButton` does.

## Tests (failing first: `tests/test_ask_panel_enter.gd`)
- Emitting `text_submitted` on `AskBox/VBox/InputRow/QuestionInput` calls `submit_question` with the typed text and routes through the same path as clicking `AskButton`.
- Pressing Enter with empty/whitespace text does not submit a question.
