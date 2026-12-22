# frozen_string_literal: true

require_relative "../../utils/blank"
require_relative "../../utils/iso_date"

module OmnifocusMcp
  module Tools
    module Presenters
      # Pure-string formatters for `query_omnifocus` results.
      #
      # Exposes `format_tasks`, `format_projects`, `format_folders`,
      # `format_query_results`, `format_filters`. Used by
      # {Definitions::QueryOmnifocusTool} to build the user-facing text reply.
      module QueryResults
        # [filter key, formatter, include-when]. :present includes truthy values;
        # :non_nil also includes false. Order is the order shown to the user.
        FILTER_FORMATTERS = [
          ["projectId", ->(v) { %(project ID: "#{v}") }, :present],
          ["projectName", ->(v) { %(project: "#{v}") }, :present],
          ["taskName", ->(v) { %(task: "#{v}") }, :present],
          ["folderId", ->(v) { %(folder ID: "#{v}") }, :present],
          ["tags", ->(v) { "tags: [#{Array(v).join(", ")}]" }, :present],
          ["status", ->(v) { "status: [#{Array(v).join(", ")}]" }, :present],
          ["flagged", ->(v) { "flagged: #{v}" }, :non_nil],
          ["dueWithin", ->(v) { format_within(label: "due", value: v) }, :present],
          ["deferredUntil", ->(v) { format_deferred(v) }, :present],
          ["plannedWithin", ->(v) { format_within(label: "planned", value: v) }, :present],
          ["hasNote", ->(v) { "has note: #{v}" }, :non_nil],
          ["inbox", ->(v) { "inbox: #{v}" }, :non_nil],
          ["dueOn", ->(v) { format_on(label: "due", value: v) }, :present],
          ["deferOn", ->(v) { format_on(label: "defer", value: v) }, :present],
          ["plannedOn", ->(v) { format_on(label: "planned", value: v) }, :present],
          ["addedWithin", ->(v) { "added within #{v} days" }, :present],
          ["addedOn", ->(v) { "added on day #{v}" }, :present],
          ["isRepeating", ->(v) { "repeating: #{v}" }, :non_nil],
          ["completedWithin", ->(v) { "completed within #{v} days" }, :present],
          ["completedOn", ->(v) { "completed on day #{v}" }, :present]
        ].freeze
        private_constant :FILTER_FORMATTERS

        TASK_SCHEDULE_DATES = { "due" => "dueDate", "defer" => "deferDate", "planned" => "plannedDate" }.freeze
        TASK_HISTORY_DATES = {
          "created" => "creationDate", "modified" => "modificationDate", "completed" => "completionDate"
        }.freeze
        private_constant :TASK_SCHEDULE_DATES, :TASK_HISTORY_DATES

        class << self
          def format_query_results(items:, entity:, filters: nil)
            return "No #{entity} found matching the specified criteria." if items.nil? || items.empty?

            output = "## Query Results: #{items.length} #{entity}\n\n"
            output << "Filters applied: #{format_filters(filters)}\n\n" if filters && !filters.empty?
            output << format_entity(items, entity)
            output
          end

          def format_filters(filters)
            f = stringify_keys(filters)

            FILTER_FORMATTERS.filter_map do |key, formatter, include_when|
              value = f[key]
              formatter.call(value) if include_when == :non_nil ? !value.nil? : value
            end.join(", ")
          end

          def format_tasks(tasks)
            tasks.map { format_task(it) }
                 .join("\n")
          end

          def format_projects(projects)
            projects.map { format_project(it) }
                    .join("\n")
          end

          def format_folders(folders)
            folders.map { format_folder(it) }
                   .join("\n")
          end

          def format_task(task)
            t = stringify_keys(task)
            parts = [
              *task_identity_parts(t),
              *date_parts(t, TASK_SCHEDULE_DATES),
              *task_detail_parts(t),
              *date_parts(t, TASK_HISTORY_DATES)
            ]
            with_note(parts.join(" "), t["note"])
          end

          def format_project(project)
            p = stringify_keys(project)
            flagged = p["flagged"] ? "🚩 " : ""
            status = project_status_segment(p["status"])
            summary = "P: #{flagged}#{p["name"]}#{status}#{format_due_segment(p["dueDate"])}"
            with_note("#{summary}#{project_location_segments(p)}", p["note"])
          end

          def format_folder(folder)
            f = stringify_keys(folder)

            project_count = f["projectCount"].nil? ? "" : " (#{f["projectCount"]} projects)"
            path          = f["path"]              ? " 📍 #{f["path"]}" : ""

            "F: #{f["name"]}#{project_count}#{path}"
          end

          private

          def stringify_keys(hash)
            return {} if hash.nil?

            hash.each_with_object({}) { |(k, v), acc| acc[k.to_s] = v }
          end

          def format_within(label:, value:)
            value.is_a?(String) ? "#{label} within #{value}" : "#{label} within #{value} days"
          end

          def format_deferred(value)
            if value.is_a?(String)
              "deferred within #{value}"
            else
              "deferred becoming available within #{value} days"
            end
          end

          def format_on(label:, value:)
            value.is_a?(String) ? "#{label} on #{value}" : "#{label} on day +#{value}"
          end

          def format_due_segment(date_str)
            formatted = Utils::IsoDate.to_date_only(date_str)
            formatted ? " [due: #{formatted}]" : ""
          end

          def lists_children?(task)
            task["hasChildren"] && task["childIds"] && !task["childIds"].empty?
          end

          def format_entity(items, entity)
            case entity.to_s
            when "tasks" then format_tasks(items)
            when "projects" then format_projects(items)
            when "folders" then format_folders(items)
            else "Unsupported entity: #{entity}"
            end
          end

          def with_note(text, note)
            Utils::Blank.blank?(note) ? text : "#{text}\n  Note: #{note}"
          end

          def date_parts(task, fields)
            fields.filter_map do |label, key|
              formatted = Utils::IsoDate.to_date_only(task[key])
              "[#{label}: #{formatted}]" if formatted
            end
          end

          def task_identity_parts(task)
            flag = task["flagged"] ? "🚩 " : ""
            [
              "• #{flag}#{task["name"] || "Unnamed"}",
              ("[#{task["id"]}]" if task["id"]),
              ("(#{task["projectName"]})" if task["projectName"])
            ].compact
          end

          def task_detail_parts(task)
            [
              estimate_part(task["estimatedMinutes"]),
              tags_part(task["tagNames"]),
              status_part(task["taskStatus"]),
              repeating_part(task["isRepeating"]),
              ("[rule: #{task["repetitionRule"]}]" if task["repetitionRule"]),
              ("[parent: #{task["parentId"]}]" if task["parentId"]),
              children_part(task)
            ].compact
          end

          def estimate_part(estimated_minutes)
            return unless estimated_minutes

            minutes = estimated_minutes.to_i
            minutes >= 60 ? "(#{minutes / 60}h)" : "(#{minutes}m)"
          end

          def tags_part(tag_names)
            "<#{Array(tag_names).join(",")}>" if tag_names && !tag_names.empty?
          end

          def status_part(task_status)
            "##{task_status.downcase}" if task_status
          end

          def repeating_part(is_repeating)
            return if is_repeating.nil?

            is_repeating ? "[repeating]" : "[not repeating]"
          end

          def children_part(task)
            "[children: #{task["childIds"].join(", ")}]" if lists_children?(task)
          end

          def project_status_segment(status)
            status && status != "Active" ? " [#{status}]" : ""
          end

          def project_location_segments(project)
            folder = project["folderName"] ? " 📁 #{project["folderName"]}" : ""
            task_count = project["taskCount"].nil? ? "" : " (#{project["taskCount"]} tasks)"
            "#{folder}#{task_count}"
          end
        end
      end
    end
  end
end
