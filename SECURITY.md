# Security

Do not open a public issue with secrets, tokens, or personal data.

For a vulnerability in conectar, use GitHub's private vulnerability reporting
on this repository when it is enabled, or contact the maintainer through the
GitHub profile of the repository owner. We will not ask you to paste
credentials, `config/master.key`, or PEM files in issues or pull requests.

Production secrets live in GitHub environment Secrets and in files that are
not in git (`config/master.key`, `.env`, `.kamal/files/*.pem`). Do not commit
them.
