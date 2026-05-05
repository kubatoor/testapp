---
paths:
  - "**/*.java"
---

# Java Code Standards

- Use constructor injection, never field injection
- Use `Optional` return types instead of nullable returns
- Use `@Valid` on all request body parameters
- Use `ResponseEntity<>` for controller return types
- Handle exceptions with `@ControllerAdvice`
- Use SLF4J logger, never `System.out.println`
- Use Lombok `@Builder` and `@Data` sparingly — prefer records for DTOs
