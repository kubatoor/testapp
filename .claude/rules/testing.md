# Testing Standards

- Every service class needs unit tests
- Every controller needs integration tests with `@SpringBootTest`
- Repository tests use `@DataJpaTest`
- Flutter widget tests for all custom widgets
- Aim for 80%+ code coverage on business logic
- Write the failing test FIRST when fixing bugs
- Never mock the class under test
