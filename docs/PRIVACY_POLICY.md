# Privacy Policy

**Effective Date:** [Insert Date]

## 1. Introduction
CK-B is an independent Kubernetes certification exam simulator. This Privacy Policy explains how we handle user data and ensure transparency regarding data collection and usage.

## 2. No Affiliation
CK-B is **not affiliated with, endorsed by, or associated with the Cloud Native Computing Foundation (CNCF), the Linux Foundation, or PSI.** Any references to Kubernetes, CKAD, CKA, or CKS are for descriptive purposes only, and all trademarks belong to their respective owners.

## 3. Data Collection
We collect minimal data necessary to improve CK-B. This may include:
- Basic user preferences and settings.
- Anonymous analytics for performance improvements.

These analytics, and any feedback you submit, are sent to the server of the original CK-X project. Set `TRACK_METRICS=false` in `docker-compose.yaml` to turn this off.

### Without an account
Your browser remembers which questions you checked and solved, your exam scores, and when. This stays in your browser, until you clear its data or add it to an account.

### Accounts
An account is optional. If you create one, this is stored on the server that runs your copy of CK-B, and nowhere else:
- Your username and a hash of your password, not the password itself.
- Which questions you checked and solved, your exam scores, and when. This includes what your browser remembers from before, if you choose to add it.

One cookie keeps you logged in for 30 days after your last visit. Whoever runs the server can delete your account and its history, as described in the [deployment guide](../scripts/COMPOSE-DEPLOY.md#accounts).

We **do not** ask for other personal information, sell user data, or share it with anyone else.

## 4. Use of Third-Party Tools
CK-B may utilize open-source components and third-party tools, which are subject to their respective licenses. Users are responsible for reviewing those licenses where applicable.

## 5. No Guarantees
CK-B is provided for educational purposes only. We do **not** guarantee:
- That the content reflects actual CKAD, CKA, or CKS exam questions.
- That using CK-B will result in passing any certification exam.

## 6. Question Content
All questions in CK-B are either **originally created** for educational purposes or **contributed by community contributors**. We do **not copy or reproduce** actual exam questions from any official sources.

## 7. Policy Changes
We may update this Privacy Policy from time to time. Continued use of CK-B after any changes implies acceptance of the updated terms.
