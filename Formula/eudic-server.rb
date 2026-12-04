class EudicServer < Formula
  desc "Local Google Translate v2 compatible HTTP API backed by macOS Eudic"
  homepage "https://github.com/ginqi7/eudic-server"
  # 还没有 release tag，先钉在 commit 上。打了 v0.1.0 tag 之后换成：
  #   url "https://github.com/ginqi7/eudic-server/archive/refs/tags/v0.1.0.tar.gz"
  #   version "0.1.0"
  url "https://github.com/ginqi7/eudic-server/archive/a43b56a20fd5900f85c41c95d6cec9f196ba0f1d.tar.gz"
  version "0.1.0"
  sha256 "09c186dbe82b47478963589858b0f799de204d435839c60a187f32ecd92e90b6"
  license :cannot_represent
  head "https://github.com/ginqi7/eudic-server.git", branch: "master"

  depends_on :macos
  depends_on "python@3.13"

  def install
    # 脚本本身是 `#!/usr/bin/env python3`；钉死到 formula 依赖的解释器，
    # 免得出 bin 之后落到没装 Command Line Tools 的 /usr/bin/python3 上。
    inreplace "eudic_server.py",
              "#!/usr/bin/env python3",
              "#!#{Formula["python@3.13"].opt_bin}/python3"

    bin.install "eudic_server.py" => "eudic-server"
    doc.install "README.md"
  end

  service do
    run [opt_bin/"eudic-server", "--port", "8787"]
    keep_alive true
    working_dir var
    log_path var/"log/eudic-server.log"
    error_log_path var/"log/eudic-server.log"
  end

  def caveats
    <<~EOS
      依赖本机已安装并登录的欧路词典 (Eudic.app)，它提供词典缓存和翻译 KV：
        ~/Library/Caches/com.eusoft.eudic/Cache.db
        ~/Library/Eudb_en/kvCache/TranslationResult

      常驻启动：
        brew services start eudic-server
      或前台跑（默认 127.0.0.1:8787）：
        eudic-server --port 8787

      首次触发查词时系统会询问「终端/脚本要控制 Eudic」，需要允许。
      自动化脚本请加 trigger=0，否则会把欧路词典切到前台：
        curl 'http://127.0.0.1:8787/language/translate/v2?q=hola&target=zh-CN&trigger=0'
    EOS
  end

  test do
    assert_match "--port", shell_output("#{bin}/eudic-server --help")

    require "net/http"
    require "timeout"

    port = free_port
    pid = spawn bin/"eudic-server", "--port", port.to_s
    begin
      Timeout.timeout(30) do
        loop do
          begin
            body = Net::HTTP.get(URI("http://127.0.0.1:#{port}/health"))
            assert_match "cache_db", body
            break
          rescue SystemCallError, IOError, Net::HTTPBadResponse
            sleep 0.2
          end
        end
      end
    ensure
      Process.kill("TERM", pid)
      Process.wait(pid)
    end
  end
end
