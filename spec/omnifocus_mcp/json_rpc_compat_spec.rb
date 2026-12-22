# frozen_string_literal: true

require "stringio"
require "omnifocus_mcp/json_rpc_compat"

RSpec.describe OmnifocusMcp::JsonRpcCompat do
  describe ".normalize_line" do
    subject(:normalized) { described_class.normalize_line(line) }

    context "when the line is US-ASCII-labelled but contains UTF-8 bytes" do
      let(:line) { "#{'{"name":"café"}'.b.force_encoding(Encoding::US_ASCII)}\n" }

      it "returns the stripped UTF-8 string" do
        expect(normalized).to eq('{"name":"café"}')
      end
    end

    context "when the line is blank after stripping" do
      let(:line) { "  \n" }

      it "returns an empty string" do
        expect(normalized).to eq("")
      end
    end
  end

  describe "patched FastMcp::Transports::StdioTransport" do
    subject(:transport) { FastMcp::Transports::StdioTransport.new(server, logger: Logger.new(nil)) }

    let(:server) { instance_double(FastMcp::Server, handle_request: nil) }

    def json_line(payload) = "#{JSON.generate(payload)}\n"

    describe "#start" do
      around do |example|
        original_stdin = $stdin
        $stdin = StringIO.new(input)
        example.run
      ensure
        $stdin = original_stdin
      end

      context "with blank lines between messages" do
        let(:input) { "\n   \n{\"jsonrpc\":\"2.0\"}\n" }

        it "skips the blank lines" do
          transport.start

          expect(server).to have_received(:handle_request).once
        end

        it "processes the non-blank line, stripped" do
          transport.start

          expect(server).to have_received(:handle_request).with('{"jsonrpc":"2.0"}', headers: {})
        end
      end

      context "when processing a message raises" do
        let(:input) { "{}\n" }
        let(:expected_reply) do
          json_line(jsonrpc: "2.0", error: { code: -32_000, message: "Internal error: boom" }, id: 0)
        end

        before { allow(server).to receive(:handle_request).and_raise(StandardError, "boom") }

        it "replies with an internal error using id 0" do
          expect { transport.start }.to output(expected_reply).to_stdout
        end
      end
    end

    describe "#send_error" do
      it "replaces a nil id with 0" do
        expect { transport.send(:send_error, -32_600, "bad") }
          .to output(json_line(jsonrpc: "2.0", error: { code: -32_600, message: "bad" }, id: 0)).to_stdout
      end
    end

    it "is prepended exactly once when applied again" do
      described_class.apply!

      expect(FastMcp::Transports::StdioTransport.ancestors.count(described_class::StdioTransportPatch)).to eq(1)
    end
  end
end
