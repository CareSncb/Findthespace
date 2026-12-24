import fs from "node:fs";
import sharp from "sharp";
const root = "ios/App/App/";
const delegate = root + "SceneDelegate.swift";
const swift = fs.readFileSync(delegate, "utf8");
if (!swift.includes("ClayController"))
  fs.writeFileSync(
    delegate,
    "import WebKit\n" +
      swift.replace("CAPBridgeViewController()", "ClayController()") +
      `
final class ClayController: CAPBridgeViewController {
    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        webView?.evaluateJavaScript("window.dispatchEvent(new Event('memorywarning'))")
    }
}
`,
  );
const path = root + "Info.plist";
if (!fs.readFileSync(path, "utf8").includes("UIFileSharingEnabled"))
  fs.writeFileSync(
    path,
    fs
      .readFileSync(path, "utf8")
      .replace("armv7", "arm64")
      .replace(
        "<key>CAPACITOR_DEBUG",
        "<key>UIFileSharingEnabled</key><true/><key>LSSupportsOpeningDocumentsInPlace</key><true/><key>UIRequiresFullScreen</key><true/><key>CAPACITOR_DEBUG",
      ),
  );
for (const folder of ["AppIcon.appiconset", "Splash.imageset"]) {
  const base = root + "Assets.xcassets/" + folder + "/";
  const dim = folder.startsWith("App") ? 1024 : 2732;
  const svg =
    '<svg width="' +
    dim +
    '" height="' +
    dim +
    '" viewBox="0 0 100 100" xmlns="http://www.w3.org/2000/svg"><rect width="100" height="100" fill="#ffdb85"/><g transform="' +
    (dim === 1024 ? "" : "translate(35 35) scale(.3)") +
    '"><path fill="#ed7453" d="M22 40Q11 -10 46 30L55 30Q90 -10 78 40Z"/><rect x="11" y="24" rx="31" width="78" height="64" fill="#19b9ac"/><g fill="#382c52"><circle cx="34" cy="51" r="6"/><circle cx="66" cy="51" r="6"/></g><path d="M39 66 Q50 80 61 66" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/></g></svg>';
  for (const file of fs.readdirSync(base).filter((x) => x.endsWith(".png")))
    await sharp(Buffer.from(svg))
      .removeAlpha()
      .png()
      .toFile(base + file);
}
