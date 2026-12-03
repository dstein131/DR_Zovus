# frozen_string_literal: true

# Reads a .lic file the way Lich's Script#initialize does before running it.
#
# Lich treats every line that is only a word and a colon ("Usage:") as a
# script label, wherever it is, including inside a =begin/=end comment. It
# cuts the file at each label, and a file with any label loses its trusted
# binding. A script that is one Ruby program must therefore contain no such
# line; this loader refuses one, as running the first piece alone would.
module LichScript
  LABEL = /^([\d_\w]+):$/

  def self.source(path)
    lines = File.readlines(path, chomp: true, encoding: 'UTF-8')
    labels = lines.each_with_index.select { |line, _| line.match?(LABEL) }
    unless labels.empty?
      found = labels.map { |line, index| "line #{index + 1} `#{line}`" }.join(', ')
      raise ArgumentError, "#{File.basename(path)}: Lich would split this script at #{found}"
    end
    lines.map { |line| "#{line}\n" }.join
  end
end
