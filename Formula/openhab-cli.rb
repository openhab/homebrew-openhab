class OpenhabCli < Formula
  desc "Homebrewed CLI for openHAB - Empowering the smart home"
  homepage "https://www.openhab.org/"
  url "https://github.com/openhab/homebrew-openhab/archive/refs/tags/cli-v0.4.tar.gz"
  sha256 "c37476369126b1c06c8ee4e6be5ef0f52651dea54845f4d1421d7607d12a3839"
  license "EPL-2.0"

  def install
    bin.install "Bin/openhab-cli" => "openhab-cli"
    chmod 0755, bin/"openhab-cli"
  end

  test do
    assert_path_exists bin/"openhab-cli", "openHAB CLI tool missing"
  end
end
