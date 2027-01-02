
![Master Kubernetes the Right Way (2)](https://github.com/user-attachments/assets/16edd8d8-5f96-4422-8659-3bb490b77204)

# CK-B Simulator 🚀

> **Cloned from [sailor-sh/CK-X](https://github.com/sailor-sh/CK-X)** at commit [`fef44a7`](https://github.com/sailor-sh/CK-X/commit/fef44a7f4421c144ad33db7635e18f7196b8f5b0). All credit for the original project goes to its authors.
>
> Changes in this copy: questions can be scored one at a time during the exam, questions can be practiced one at a time without an exam, there are 208 additional practice questions, there is a daily challenge, users can have an account with their history, and the premium mock exam bundle is removed.


A powerful Kubernetes certification practice environment that provides a realistic exam-like experience for kubernetess exam preparation.

## Major Features

- **Realistic exam environment** with web-based interface and remote desktop support
- **Practice by question**: more than 300 questions for CKA, CKAD, CKS, Docker, Helm, Linux, networking, security, Ansible and Terraform. Pick one, solve it without a timer, check it, and see the solution
- **Containers or virtual machines**: you choose what practice runs on. Containers work on every computer. With virtual machines, you can also open questions about the machines of a cluster, on three Ubuntu nodes with a kubeadm cluster
- **Daily challenge**: one question a day, the same for everybody, with a calendar of past challenges and a streak. A new one starts at 00:00 UTC
- **Accounts and history** (optional): sign up to save what you solve, and see your activity calendar, streaks, progress by topic and exam scores. The History page finds anything you did before, by word, subject, topic, result or date. Without an account, your browser remembers what you did, and you can add it when you sign up or log in
- Comprehensive practice labs for **CKAD, CKA, CKS**, and other Kubernetes certifications
- **Smart evaluation system** with real-time solution verification
- **Docker-based deployment** for easy setup and consistent environment
- **Timed exam mode** with real exam-like conditions and countdown timer, or without a time limit if you prefer 


## 

Demo video of the original CK-X Simulator:

[![CK-X Simulator Demo](https://img.youtube.com/vi/EQVGhF8x7R4/0.jpg)](https://www.youtube.com/watch?v=EQVGhF8x7R4)

## Installation

You need Docker with Docker Compose. On Windows, enable WSL2 in Docker Desktop.

```bash
git clone https://github.com/butteeer/CK-B.git
cd CK-B
docker compose up -d --build
```

The first build takes a while. Then open http://localhost:30080.

More details are in the [Deployment Guide](scripts/COMPOSE-DEPLOY.md).

## Community & Support

- Join our [Discord Community](https://discord.gg/6FPQMXNgG9) for discussions and support
- Feature requests and pull requests are welcome

## Adding New Labs

Check our [Lab Creation Guide](docs/how-to-add-new-labs.md) for instructions on adding new labs.

## Contributing

We welcome contributions! Whether you want to:
- Add new practice labs
- Improve existing features
- Fix bugs
- Enhance documentation


## Disclaimer

CK-B is an independent tool, not affiliated with CNCF, Linux Foundation, or PSI. We do not guarantee exam success. Please read our [Privacy Policy](docs/PRIVACY_POLICY.md) and [Terms of Service](docs/TERMS_OF_SERVICE.md) for more details about data collection, usage, and limitations.

## Acknowledgments

- [DIND](https://www.docker.com/)
- [K3D](https://k3d.io/stable/)
- [Node](https://nodejs.org/en)
- [Nginx](https://nginx.org/)
- [ConSol-Vnc](https://github.com/ConSol/docker-headless-vnc-container/)
- The projects some practice questions are based on, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## License

This project is licensed under the Business Source License 1.1 (BSL 1.1). Personal, educational, research, and non-production use is allowed, but commercial/production usage and SaaS monetization require a separate commercial license from Sailor.sh. See the `LICENSE` file for full terms.
