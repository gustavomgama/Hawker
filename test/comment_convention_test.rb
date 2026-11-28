require "test_helper"

class CommentConventionTest < ActiveSupport::TestCase
  COMMENT_LINE = /\A\s*(#|\/\/|\/\*|<%#)/

  test "no file the app owns carries a comment" do
    offenders = Rails.root.glob("app/**/*.{rb,erb,js,css}").flat_map do |path|
      path.readlines.each_with_index.filter_map do |line, index|
        "#{path.relative_path_from(Rails.root)}:#{index + 1}" if line.match?(COMMENT_LINE)
      end
    end

    assert_empty offenders
  end
end
