# Evaluate fixture

A post with every block Evaluate marks up, and what the editor searches when it applies a finding.

| File | What it is |
|---|---|
| `post.html` | The post as Quill saves it |
| `post.footnotes.json` | Its `footnotes` meta |
| `post.editor-text.txt` | The editor's search text for that post (`_editorSearchText().text`) |

`Scripts/test-editor-evaluate.js` fails if the editor's text stops matching `post.editor-text.txt`; `EvaluationPromptsTests.postTextMatchesEditorText` checks that every line of `EvaluationPrompts.postText` can be found in it, except the `[Image: …]` lines, whose alt text the editor's text doesn't hold.

After changing `post.html`, regenerate `post.editor-text.txt` from the real editor (write `win._editorSearchText().text` from the `the editor search text` test), never by hand.
