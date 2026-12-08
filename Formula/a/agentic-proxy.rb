class AgenticProxy < Formula
  desc "Hub that pools AI coding subscriptions behind one compatible API endpoint"
  homepage "https://github.com/dhee9000/agentic-proxy"
  url "https://github.com/dhee9000/agentic-proxy/archive/refs/tags/agentic-proxy-v0.1.0.tar.gz"
  sha256 "dae050965885ed26b7f9698d324f4f9d530da1581ba0295502e50d07222c178d"
  license "MIT"
  head "https://github.com/dhee9000/agentic-proxy.git", branch: "main"

  livecheck do
    url :stable
    regex(/^agentic-proxy-v?(\d+(?:\.\d+)+)$/i)
  end

  depends_on "go" => :build

  def install
    # The fork is built without cgo everywhere (see AGENTS.md).
    ENV["CGO_ENABLED"] = "0"
    ldflags = %W[
      -s -w
      -X main.Version=#{version}
      -X main.Commit=homebrew
      -X main.BuildDate=#{time.iso8601}
    ]
    system "go", "build", *std_go_args(ldflags:, output: bin/"agentic-proxy"), "./cmd/server"

    # Reference config shipped next to the binary; the live copy lives in etc.
    pkgshare.install "ops/config.hub.example.yaml" => "config.example.yaml"
    pkgshare.install "ops/clients"
  end

  post_install_steps do
    mkdir_p "agentic-proxy", base: :etc
    mkdir_p "agentic-proxy", base: :var
    mkdir_p "log/agentic-proxy", base: :var
    unless_path_exists "agentic-proxy/config.yaml", base: :etc do
      copy "config.example.yaml", "agentic-proxy/config.yaml",
           source_base: :pkgshare, target_base: :etc, overwrite: false
      set_permissions "agentic-proxy/config.yaml", "0600", base: :etc, recursive: false
    end
  end

  def caveats
    <<~EOS
      Config:        #{etc}/agentic-proxy/config.yaml
      Credentials:   ~/.cli-proxy-api (auth-dir, unless changed in the config)
      Logs:          #{var}/log/agentic-proxy/

      Set management.secret-key and access.api-keys in the config, then:
        brew services start agentic-proxy

      Panel: http://127.0.0.1:8317/management.html
      Sign in to a provider with the panel, or from a shell:
        agentic-proxy --config #{etc}/agentic-proxy/config.yaml -claude-login
    EOS
  end

  service do
    run [opt_bin/"agentic-proxy", "--config", etc/"agentic-proxy/config.yaml", "--no-browser"]
    keep_alive true
    working_dir var/"agentic-proxy"
    log_path var/"log/agentic-proxy/stdout.log"
    error_log_path var/"log/agentic-proxy/stderr.log"
    environment_variables PATH: std_service_path_env
  end

  test do
    output = shell_output("#{bin}/agentic-proxy --config /nonexistent/config.yaml 2>&1", 1)
    assert_match(/config|not found|no such file/i, output)
  end
end
