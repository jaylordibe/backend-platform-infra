# Operations

Before production traffic:

- staging plan/apply tested
- migrations tested
- rollback tested
- database restore tested
- Redis reconnect tested
- worker termination tested
- scheduler duplicate-execution behavior tested
- storage authorization tested
- alerts deliver to a real operator
- budget alerts configured
- max application scale checked against DB connection capacity

Do not treat "Terraform applied successfully" as production validation.
