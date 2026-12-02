# tools/

`test-signing.p12` is a **public test signing key** (alias `wn-test`, password `wirelessnote-test`).
CI uses it only when the `KEYSTORE_BASE64` secret is not set, so test APKs keep the same
signature between builds and can be installed over each other without uninstalling.
It must never be used to publish the app. A real release key goes into GitHub Secrets.
