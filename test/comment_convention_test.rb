require "test_helper"

class CommentConventionTest < ActiveSupport::TestCase
  COMMENT_LINE = /\A\s*(#|\/\/|\/\*|<%#)/
  GUARDED = %w[app/**/*.{rb,erb,js,css} config/routes.rb config/importmap.rb config/ci.rb db/migrate/*.rb].freeze

  test "no file the app owns carries a comment" do
    offenders = Rails.root.glob(GUARDED).flat_map do |path|
      path.readlines.each_with_index.filter_map do |line, index|
        "#{path.relative_path_from(Rails.root)}:#{index + 1}" if line.match?(COMMENT_LINE)
      end
    end

    assert_empty offenders
  end
end
