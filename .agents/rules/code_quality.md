---
trigger: always_on
---
# Code Quality & Architecture Rules

- **No Premature Abstraction:** Write simple, readable, explicit code. Avoid clever one-liners or overly complex patterns.
- **Strict Separation of Concerns:** Keep UI components purely presentational. Move business logic, persistence, network/API calls, and state transformations into dedicated services, engines, or ViewModels.
- **Explicit Types & Validation:** Use strict typing (no `any` or untyped dictionaries). Validate external inputs, form fields, and API/file payloads at the boundary before mutating state.
- **Clean Error Handling:** Never fail silently or leave empty `catch {}` blocks. Propagate, log, or map errors into clear, actionable UI/ViewModel error states (for genuinely ignorable cancellations such as sleep cancellation, handle explicitly with a comment).
- **Scope Discipline:** Only modify code directly related to the current task. Do not refactor unrelated files or add unrequested dependencies unless asked.
