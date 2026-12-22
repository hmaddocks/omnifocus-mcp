# frozen_string_literal: true

require "json"

require_relative "query_results"

module OmnifocusMcp
  module Tools
    module Presenters
      module QueryReply
        class << self
          def format(args:, params:, match:)
            return JSON.pretty_generate(json_payload(args:, params:, match:)) if output_format(params) == "json"
            return "Found #{match.count} #{params.entity} matching your criteria." if params.summary

            text_reply(args:, params:, match:)
          end

          def failure(error) = "Query failed: #{error}"

          private

          def text_reply(args:, params:, match:)
            items = match.items || []
            QueryResults.format_query_results(items:, entity: params.entity, filters: args[:filters]).then do |output|
              params.limit && items.length == params.limit ? output + limit_warning(params.limit) : output
            end
          end

          def output_format(params)
            params.respond_to?(:to_h) ? params.to_h[:format] : nil
          end

          def json_payload(args:, params:, match:)
            {
              entity: params.entity,
              count: match.count,
              items: match.items,
              filters: args[:filters] || {},
              fields: params.fields,
              limit: params.limit,
              sortBy: args[:sortBy],
              sortOrder: params.sort_order,
              includeCompleted: params.include_completed == true,
              summary: params.summary == true
            }
          end

          def limit_warning(limit)
            "\n\n⚠️ Results limited to #{limit} items. More may be available."
          end
        end
      end
    end
  end
end
