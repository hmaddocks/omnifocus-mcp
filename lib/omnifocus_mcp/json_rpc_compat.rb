# frozen_string_literal: true

# Cursor's MCP client rejects JSON-RPC error responses with `"id": null`
# (fast-mcp 1.6 emits null when the request id is unknown). Coerce those to 0
# and ignore blank stdin lines so empty writes do not produce invalid responses.
module OmnifocusMcp
  module JsonRpcCompat
    UNKNOWN_REQUEST_ID = 0

    module_function

    def apply!
      $stdin.set_encoding(Encoding::UTF_8) if $stdin.respond_to?(:set_encoding)
      patch_server_send_error!
      patch_stdio_transport!
    end

    def normalize_id(id) = id.nil? ? UNKNOWN_REQUEST_ID : id

    # MCP clients send UTF-8 JSON, but stdio may be US-ASCII-labelled (same as
    # osascript stdout in ScriptRunner). Re-label before strip/parse.
    def normalize_line(line) = line.to_s.dup.force_encoding(Encoding::UTF_8).strip

    def patch_server_send_error!
      return if server_send_error_patched?

      FastMcp::Server.class_eval do
        alias_method :send_error_without_json_rpc_compat, :send_error

        def send_error(code, message, id = nil)
          send_error_without_json_rpc_compat(code, message, OmnifocusMcp::JsonRpcCompat.normalize_id(id))
        end
      end
    end
    private_class_method :patch_server_send_error!

    def patch_stdio_transport!
      return if stdio_transport_patched?

      FastMcp::Transports::StdioTransport.prepend(StdioTransportPatch)
    end
    private_class_method :patch_stdio_transport!

    def server_send_error_patched?
      FastMcp::Server.private_method_defined?(:send_error_without_json_rpc_compat)
    end
    private_class_method :server_send_error_patched?

    def stdio_transport_patched?
      FastMcp::Transports::StdioTransport <= StdioTransportPatch
    end
    private_class_method :stdio_transport_patched?

    # Prepended into FastMcp::Transports::StdioTransport by {JsonRpcCompat.apply!}.
    # Mirrors fast-mcp 1.6's `start`, but skips blank lines and re-labels input as UTF-8.
    module StdioTransportPatch
      def start
        @logger.info("Starting STDIO transport")
        @running = true

        while @running && (line = $stdin.gets)
          stripped = JsonRpcCompat.normalize_line(line)
          process_message_safely(stripped) unless stripped.empty?
        end
      end

      private

      def process_message_safely(message)
        process_message(message)
      rescue StandardError => e
        @logger.error("Error processing message: #{e.message}")
        @logger.error(e.backtrace.join("\n"))
        send_error(-32_000, "Internal error: #{e.message}")
      end

      def send_error(code, message, id = nil)
        super(code, message, JsonRpcCompat.normalize_id(id))
      end
    end
  end
end
