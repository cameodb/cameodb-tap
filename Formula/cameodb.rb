# For 0.4.0, whose download is the program alone. The next release replaces this file with the one
# made from crates/server/macos/cameodb.rb in cameodb/cameodb.
class Cameodb < Formula
  desc "Search database that connects your data to AI"
  homepage "https://cameodb.com"
  url "https://dl.cameodb.com/mac/cameodb"
  version "0.4.0"
  sha256 "7cdd93d56feb5ff3b9e43322bd4bf9aeda68925064e90858d963205f9b20dcac"
  license all_of: ["Apache-2.0", "MIT", "FSL-1.1-ALv2"]

  depends_on arch: :arm64
  depends_on :macos

  def install
    chmod 0755, "cameodb"
    libexec.install "cameodb"
    # 0.4.0 keeps the open-files limit it is started with: 256 for a service and in Terminal, which
    # ten indexes use up. Later versions raise it themselves.
    (bin/"cameodb").write <<~SH
      #!/bin/sh
      limit=$(ulimit -Sn)
      if [ "$limit" != unlimited ] && [ "$limit" -lt 65536 ]; then ulimit -Sn 65536; fi
      exec "#{opt_libexec}/cameodb" "$@"
    SH
    chmod 0755, bin/"cameodb"

    # The 0.4.0 download is the program alone; later ones bring this file with them.
    (buildpath/"cameodb.toml").write <<~'TOML'
      # CameoDB on macOS, as Homebrew installs it: /opt/homebrew/etc/cameodb/cameodb.toml.
      #
      # The same settings the Linux packages ship, with Homebrew's paths, and for this machine alone:
      # profile "local" on 127.0.0.1, since nothing authenticates a caller until [security] is enabled
      # below. To serve other machines, enable it, then set profile = "internal" and
      # bind_address = "0.0.0.0" (docs/DEPLOYMENT.md, "macOS: Homebrew").
      #
      # An upgrade keeps your edits and puts the new default beside this file, as cameodb.toml.default.
      # Uninstalling leaves it, with the data and logs.
      #
      # After editing: `cameodb check-config -c /opt/homebrew/etc/cameodb/cameodb.toml`, then
      # `brew services restart cameodb`.

      # Key and tenant files beside this one, one per tenant by convention: each adds
      # [[security.api_keys]] entries and [security.tenants.<name>] tables and nothing else, and a
      # change to one reloads the key ring by itself. Relative to this file's folder:
      # /opt/homebrew/etc/cameodb/keys.d
      # include = ["keys.d/*.toml"]

      [node]
      label = "cameodb"
      # Security posture: local (loopback only) | internal (trusted network) | external (untrusted).
      # Describes reach, not a lifecycle stage — pick by who can reach bind_address below, not by
      # whether this node is for development, testing or production. "local" refuses to start on
      # anything but a loopback bind_address.
      # Enforced at startup; run `cameodb check-config` to see the resolved rules.
      profile = "local"

      [network.http]
      bind_address = "127.0.0.1"
      port = 9480
      # Request timeout. Unset, it is derived from limits.max_record_size_mb as
      # max(60, max_record_size_mb / 10) — 60s at the default record size.
      # request_timeout_secs = 60
      # Browser origins allowed to call this node. Empty means no cross-origin access.
      cors_allowed_origins = []
      # Host names this node answers to while authentication is off, beside addresses, localhost and
      # private names. Clients that reach it as, say, db.example.com get a 421 until it is listed.
      # allowed_hosts = ["db.example.com"]
      # In-flight bodies are held in memory: this multiplied by the body ceiling has to fit inside
      # limits.total_memory_limit_mb below. 32 x 128 MB = 4096 MB. Raise them together.
      max_concurrent_requests = 32
      # Mount the /_admin/* routes. They are unauthenticated unless [security] is enabled, in
      # which case they require a key holding node-admin. Keep them off where the node is
      # reachable off-box and authentication is not on.
      admin_enabled = true

      # Authentication for the HTTP and MCP surface. Off by default so an upgrade cannot lock
      # an existing deployment out of its own data.
      [security]
      enabled = false

      # Keys minted and revoked through the node, by a service holding a role = "provisioner" key:
      # users and agents through /_keys, tenants through /_tenants. The node writes them to these
      # files, which `include` at the top of this file must read back.
      # [security.managed_files]
      # dir = "keys.d"
      # keys = "keys.toml"                    # keys with no tenant; give each one allowed_indexes
      # tenant = "{tenant}.toml"              # one file per tenant, when tenants are used

      # With authentication off every route, including /_admin/*, is open to whatever runs on this
      # machine, and to anyone who can reach the port once bind_address is opened. Before opening it,
      # mint a key:
      #   cameodb keygen --role admin --label ops \
      #     --hash-out /opt/homebrew/etc/cameodb/keys/ops --key-out ~/.cameodb/ops.key
      # then set enabled = true above and add the matching [[security.api_keys]] entry.

      # [[security.api_keys]]
      # key_hash_file = "/opt/homebrew/etc/cameodb/keys/ops"
      # role = "admin"                         # admin | writer | reader | provisioner
      # label = "ops"

      # What one caller may spend per minute: a key, or with authentication off the caller's address.
      # Measured 2026-12-20 on 8 cores, these give one caller at most half of the node — of 77,000
      # searches a minute over a 500,000-document index, and of 14.8 million bulk-loaded documents — so
      # a runaway caller always leaves the other half; a smaller machine gives a caller more of itself.
      # A key or tenant that needs more, such as an ingestion or a service key, sets its own `limits`
      # (0 lifts a meter). With authentication off behind a reverse proxy every caller is one address:
      # turn authentication on, or raise these.
      [security.limits]
      tool_calls_per_minute = 36000           # MCP tool calls and HTTP searches; 0 disables the meter
      tool_call_burst = 6000                  # spendable at once: ten seconds of the rate
      write_documents_per_minute = 7200000    # documents through the write routes; 0 disables the meter
      write_burst = 480000                    # 120 of the 4,000-document batches `data load` sends

      [limits]
      max_record_size_mb = 64
      # 0 derives it from max_record_size_mb (+64 MB for framing).
      max_body_size_mb = 0
      # The node's memory budget: the indexer pool is sized from it.
      total_memory_limit_mb = 4096

      [mcp]
      # Longest description an index and a field may be given, in characters. Descriptions are what an
      # agent chooses an index and a field by: list_indexes returns one per index, describe_index one
      # per field. Checked when a schema is declared, never against what is stored.
      max_index_description_chars = 512
      max_field_description_chars = 200

      # CameoDB Studio, the browser workbench, at /studio/. Its files are public and hold no data: what it
      # shows, it asks of the API with the key its user pastes. Left out, `enabled` follows the profile,
      # served except under "external"; false leaves its routes unmounted.
      [studio]
      # enabled = true

      # CameoDB Console, at /console/, where the node is managed: its load and memory, what agents are told
      # over MCP, and Studio's files. Public files too, and of no use without an admin key. `enabled` is
      # read as Studio's is, apart from it, so a node can offer Studio and not the Console.
      [console]
      # enabled = true

      [network.cluster]
      enabled = false
      bind_address = "0.0.0.0"
      cluster_port = 9580
      cluster_name = "cameodb-cluster"
      seed_nodes = []

      [storage]
      data_paths = ["/opt/homebrew/var/cameodb"]
      wal_sync = true
      # Skip the full redb repair on a restart after a crash, at a second flush per commit.
      quick_repair = true
      # What stored documents are compressed with when written: "lz4" (default) or "zstd".
      document_compression = "lz4"
      default_batch_size = 2000
      num_shards_init = 4
      max_shards_per_node = 8
      writer_core_affinity = true
      shard_affine_dispatch = false
      worker_core_affinity = false

      [search]
      indexer_memory_min_mb = 32
      indexer_memory_max_mb = 512
      memory_pressure_threshold_percent = 80
      search_threads = 8
      max_concurrent_shard_searches = 32
      max_concurrent_remote_searches = 8
      commit_interval_ms = 2000
      supervisor_timeout_secs = 3
      default_search_limit = 10

      # The service's log. One file a day, 14 kept; what it prints before this is opened, such as a
      # config that cannot be read, goes to service.log in the same directory.
      # Warnings from everywhere, and the node's own start and stop messages; the write path's
      # per-request lines stay out, which at "info" would come to millions a day on a busy node.
      [logging]
      directory = "/opt/homebrew/var/log/cameodb"
      max_files = 14
      level = "warn,cameodb=info,cameodb::http_server=warn"
    TOML
    # The file names Homebrew's usual prefix; another one is possible.
    inreplace "cameodb.toml", "/opt/homebrew", HOMEBREW_PREFIX
    # Keeps a file that is there: the new default then goes beside it, as cameodb.toml.default.
    pkgetc.install "cameodb.toml"
  end

  # The data and the keys are for the user the service runs as alone.
  post_install_steps do
    mkdir_p "cameodb", base: :var
    mkdir_p "log/cameodb", base: :var
    mkdir_p "keys", base: :pkgetc
    mkdir_p "keys.d", base: :pkgetc
    set_permissions "cameodb", "0700", base: :var, recursive: false
    set_permissions ["keys", "keys.d"], "0700", base: :pkgetc, recursive: false
  end

  def caveats
    <<~EOS
      Studio, to browse and search:  http://localhost:9480/studio/
      Config:  #{pkgetc}/cameodb.toml
      Data:    #{var}/cameodb
      Logs:    #{var}/log/cameodb

      The node answers this machine only, without authentication.
      Uninstalling keeps the config, data and logs.
    EOS
  end

  service do
    run [opt_bin/"cameodb", "--config", etc/"cameodb/cameodb.toml"]
    # Started again after a failure, not after a stop.
    keep_alive successful_exit: false
    # The node ends by itself after 120 s if it cannot close its files. launchd was seen to take
    # this as 60 (macOS 27.3).
    stop_timeout 150
    error_log_path var/"log/cameodb/service.log"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/cameodb --version")

    port = free_port
    (testpath/"cameodb.toml").write <<~TOML
      [node]
      profile = "local"
      [network.http]
      bind_address = "127.0.0.1"
      port = #{port}
      [storage]
      data_paths = ["#{testpath}/data"]
    TOML
    pid = spawn bin/"cameodb", "--config", testpath/"cameodb.toml"
    begin
      health = shell_output("curl -s --retry 20 --retry-delay 1 --retry-connrefused " \
                            "http://127.0.0.1:#{port}/_cluster/health")
      assert_match '"status":"green"', health
    ensure
      Process.kill "TERM", pid
      Process.wait pid
    end
  end
end
