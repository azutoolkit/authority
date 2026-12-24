module Authority
  # A list kept in one text column, separated by spaces.
  module WordList
    def self.parse(text : String) : Array(String)
      text.split(' ', remove_empty: true)
    end

    def self.join(words : Enumerable(String)) : String
      words.map(&.strip).reject(&.empty?).uniq!.join(' ')
    end
  end
end
