# frozen_string_literal: true

require 'json'

module ZovosBlockRecord
  def self.append(path, record)
    File.open(path, 'a+b') do |file|
      raise Errno::EWOULDBLOCK, 'training log is busy' unless file.flock(File::LOCK_EX | File::LOCK_NB)

      file.puts(JSON.generate(record))
      file.flush
      if file.stat.size > 1_000_000
        file.rewind
        keep = file.readlines.last(500)
        file.truncate(0)
        file.write(keep.join)
      end
    end
  end
end
