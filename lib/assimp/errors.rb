# frozen_string_literal: true

module Assimp
  class Error < StandardError; end
  class ImportError < Error; end
  class LibraryError < Error; end
  class IncompatibleLibraryError < LibraryError; end
  class ReleasedError < Error; end
end
