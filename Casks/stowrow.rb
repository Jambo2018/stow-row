cask "stowrow" do
  version "0.2.0"
  sha256 "30d678dbe2f9675179ec05c4d0a108c2b16c7d266900923e9fc94b09d649ac1c"

  url "https://github.com/Jambo2018/stow-row/releases/download/v#{version}/StowRow-macos-arm64.zip"
  name "StowRow"
  desc "Group and hide third-party menu bar apps"
  homepage "https://jambo2018.github.io/stow-row/en/"

  depends_on arch: :arm64
  depends_on macos: ">= :golden_gate"

  app "StowRow.app"

  uninstall quit: "io.github.jambo2018.StowRow"
end
