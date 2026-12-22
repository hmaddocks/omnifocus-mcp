# frozen_string_literal: true

require_relative "../definitions/date_formatter"

module OmnifocusMcp
  module Tools
    module Presenters
      module PerspectiveView
        class << self
          def format(perspective_name, items, limit)
            output = "## #{perspective_name} Perspective (#{items.length} items)\n\n"

            if items.empty?
              output << "No items visible in this perspective."
              return output
            end

            items.each { |item| append_item(output, item) }
            append_limit_warning(output:, items:, limit:)
            output
          end

          private

          def append_item(output, item)
            output << "• #{format_parts(item).join(" ")}\n"
            append_note_preview(output, item["note"]) if item["note"] && !item["note"].to_s.strip.empty?
          end

          def format_parts(item)
            [
              title_part(item),
              ("(#{item["projectName"]})" if item["projectName"]),
              date_part("due", item["dueDate"]),
              date_part("defer", item["deferDate"]),
              estimate_part(item["estimatedMinutes"]),
              tags_part(item["tagNames"]),
              status_part(item["taskStatus"]),
              ("[#{item["id"]}]" if item["id"])
            ].compact
          end

          def title_part(item)
            flag = item["flagged"] ? "🚩 " : ""
            checkbox = item["completed"] ? "☑" : "☐"
            "#{checkbox} #{flag}#{item["name"] || "Unnamed"}"
          end

          def date_part(label, value)
            return unless value

            "[#{label}: #{Definitions::DateFormatter.format_date(value, style: :compact)}]"
          end

          def estimate_part(estimated_minutes)
            return unless estimated_minutes

            minutes = estimated_minutes.to_i
            return "(#{minutes}m)" if minutes < 60

            remainder = minutes % 60
            remainder.positive? ? "(#{minutes / 60}h#{remainder}m)" : "(#{minutes / 60}h)"
          end

          def tags_part(tag_names)
            "<#{tag_names.join(",")}>" if tag_names && !tag_names.empty?
          end

          def status_part(task_status)
            "##{task_status.downcase}" if task_status && task_status != "Available"
          end

          def append_note_preview(output, note)
            first_line = note.strip.split("\n").first.to_s
            preview = first_line.slice(0, 80)
            ellipsis = note.length > 80 || note.include?("\n") ? "..." : ""
            output << "  └─ #{preview}#{ellipsis}\n"
          end

          def append_limit_warning(output:, items:, limit:)
            return unless items.length == limit

            output << "\n⚠️ Results limited to #{limit} items. More may be available in this perspective."
          end
        end
      end
    end
  end
end
