# Code-signing the Windows build

Windows 11's **Smart App Control** blocks programs it doesn't know unless
they carry a valid code signature from a certificate Microsoft trusts.
"Unblock" and "Run anyway" don't get round it. SmartScreen's "Windows
protected your PC / Unknown publisher" box has the same cause.

`tools/release/package_windows.sh` signs `A Bridge Too Far.exe` before
zipping it whenever signing is set up, using
`tools/release/sign_windows.sh`. Signing runs on Linux (with
[Jsign](https://ebourg.github.io/jsign), which the script downloads and
checks itself), so the Windows package is still built without any Windows
tools. The certificate comes from **Azure Artifact Signing** (Microsoft
renamed it from *Azure Trusted Signing* in 2025; both names are in use).

## What it costs and who can use it

* About **$10 a month** for the Basic plan (5,000 signatures a month; a
  release uses one). Billing starts when the account is created and
  isn't prorated. Check the
  [pricing page](https://azure.microsoft.com/pricing/details/artifact-signing/).
* Needs a **paid** Azure subscription (pay-as-you-go is fine). Free,
  trial and sponsored subscriptions are refused.
* **As an individual**, you must live in the **United States or Canada**,
  and the Azure billing account must be of type *Individual*, with your
  legal name and address matching your government ID.
* **As a business** (for example Upstairs Room Software, if it's a
  registered company), the US, Canada, EU, UK, Australia, New Zealand,
  Japan, South Korea, Singapore, Switzerland, Norway and Israel qualify. You
  need business registration documents and an email address on the
  company's own domain.
* Identity checks take **1 to 30 business days**.

The certificate shows your verified name (or company name) as the
publisher. If neither route fits, a code-signing certificate from a
vendor such as SSL.com, Certum or Sectigo works too. These days the key
must live on a hardware token or in the vendor's cloud. Jsign supports
most of them (`ESIGNER`, `CRYPTOCERTUM`, `DIGICERTONE` and others), so
adding one to `sign_windows.sh` is a small change.

## One-time setup (Azure portal)

Sign in at <https://portal.azure.com> with the Microsoft account that
will pay.

1. **Subscription.** Create a pay-as-you-go subscription if you don't
   have one (*Subscriptions > Add*). For individual validation, make sure
   the billing account is *Individual* and in your legal name.
2. **Register the service.** *Subscriptions >* your subscription
   *> Resource providers*, find `Microsoft.CodeSigning`, click
   **Register**.
3. **Create the account.** Search for **Artifact Signing Accounts** and
   click **Create**. Pick the subscription, a new resource group (for
   example `abtf-signing`), a name (letters and digits, for example
   `abtfsigning`), a region near you (for example *East US*) and the
   **Basic** plan. After it's created, note the **Account URI** on its
   Overview page, for example `https://eus.codesigning.azure.net`.
4. **Give yourself the right roles.** On the account, open *Access control
   (IAM) > Add role assignment* and give your own user **Artifact Signing
   Identity Verifier**. (Older portals call these roles *Trusted Signing
   ...*.)
5. **Verify your identity.** On the account, open *Identity validations*,
   choose **Individual** (or **Organization**), then **New identity >
   Public**. Fill in the form and follow the emails. Individuals verify a
   government ID through Microsoft's partner. Wait for the status to read
   **Completed**.
6. **Create the certificate profile.** *Certificate profiles > Create >
   Public Trust*. Give it a name (for example `abtfpublic`, 5 or more
   letters and digits), pick the identity validation from step 5, leave
   *Program type* at *None*, and create it.
7. **Make a signing login for the build.** In *Microsoft Entra ID > App
   registrations > New registration*, name it `abtf-build-signing` and
   register it. Note its **Directory (tenant) ID** and **Application
   (client) ID**. Under *Certificates & secrets > New client secret*,
   create a secret and copy its **Value** (it is shown only once; set a
   reminder before it expires).
8. **Let that login sign.** Back on the certificate profile from step 6
   (or the whole account), open *Access control (IAM) > Add role
   assignment > Artifact Signing Certificate Profile Signer* and assign it
   to `abtf-build-signing`.

## Telling the build about it

Six values go into the build: the endpoint, account and profile from
steps 3 and 6, and the tenant ID, client ID and secret from step 7.

**On your own Linux machine:** copy `tools/release/signing.env.example`
to `tools/release/signing.env` (git ignores it) and fill it in. If you
use the Azure CLI, you can leave the three `AZURE_*` lines empty and run
`az login` before building.

**In the Claude cloud environment** (where the release builds have been
made so far): add these environment variables to the project's cloud
environment, entering the values yourself, never in chat:

| Variable | Value |
|---|---|
| `ABTF_SIGN_ENDPOINT` | Account URI, e.g. `https://eus.codesigning.azure.net` |
| `ABTF_SIGN_ACCOUNT` | Artifact Signing account name |
| `ABTF_SIGN_PROFILE` | Certificate profile name |
| `AZURE_TENANT_ID` | Directory (tenant) ID of the app registration |
| `AZURE_CLIENT_ID` | Application (client) ID |
| `AZURE_CLIENT_SECRET` | The client secret's Value |

The network also has to allow these hosts: `login.microsoftonline.com`
(sign-in), your region's `*.codesigning.azure.net` (signing) and
`timestamp.acs.microsoft.com` (timestamping).

## Building a signed release

```
GODOT=/path/to/godot tools/release/package_windows.sh --signed
```

`--signed` stops the build if signing isn't set up or fails, so an
unsigned zip can't go out by mistake. Without it, an unsigned package is
still built, with a warning. The script prints the signer after signing,
for example `Signed: A Bridge Too Far.exe (CN = Your Name, O = Your Name)`.
On Windows, right-click the exe, open *Properties > Digital Signatures*,
and the signature should be listed as OK.

To sign or re-sign a file by hand: `tools/release/sign_windows.sh FILE.exe`.

To test the pipeline without a real certificate, point it at a
self-signed `.pfx`: `ABTF_SIGN_PFX=test.pfx ABTF_SIGN_PFX_PASSWORD=...`.
Windows won't trust that signature. It only shows the step works.

## What to expect after signing

* **Smart App Control:** it allows an app with a valid signature when
  Microsoft's cloud service has no opinion about it yet, so a signed build
  should run straight away. (Microsoft's
  [Smart App Control FAQ](https://support.microsoft.com/windows/smart-app-control-faq-285ea03d-fa88-4d56-882e-6698afdb7003)
  describes this.)
* **SmartScreen** may still show "Windows protected your PC" for a while,
  now with your name as publisher instead of "Unknown publisher". Artifact
  Signing certificates aren't EV certificates, so SmartScreen builds
  reputation from downloads over days or weeks. You can speed this up by
  submitting the signed zip to Microsoft at <https://www.microsoft.com/wdsi>
  as *software developer*, *incorrectly detected*.
* **Each certificate lasts three days.** That's normal for Artifact
  Signing. Every signature is timestamped, so a signed release stays valid
  for good, and the build gets a fresh certificate each time it signs.
* The game data sits in the exe's `pck` section. The signature covers
  it, and Godot still finds it, so nothing in the game changes.
* The first signed release was 1.2.1, signed as Upstairs Room Software,
  LLC. `docs/INSTALL_WINDOWS.md` describes the signed program.
