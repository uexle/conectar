require "test_helper"

class PublicFrameTest < ViewComponent::TestCase
  test "skip link, navigation, the page in the 1248 px container with side hairlines, then the footer" do
    render_inline(PublicFrame.new(signed_in: false, current: :docs)) { "Page" }

    assert_equal %w[a header main footer], page.all("body > div > *", visible: :all).map(&:tag_name)
    assert_selector "a[href='#main'].sr-only", text: "Skip to content"
    assert_selector "main#main.max-w-\\[78rem\\].lg\\:border-x.max-lg\\:px-4", text: "Page"
    assert_selector "header nav a[aria-current=page][href='/docs']", text: "Docs"
  end

  test "has no daisyUI class and does not lean on the landing's shell" do
    render_inline(PublicFrame.new(signed_in: true)) { "Page" }

    classes = page.all("[class]", visible: :all).flat_map { |node| node[:class].split }
    assert_empty classes.grep(/\A(?:btn|menu|navbar|footer|landing-|font-(?:sans|outfit))/), classes.uniq.grep(/btn|landing/).inspect
  end

  test "refuses a frame with no page" do
    assert_raises(ArgumentError) { render_inline(PublicFrame.new(signed_in: false)) }
  end

  test "previews render" do
    %w[visitor signed_in].each { |scenario| render_preview(scenario, from: PublicFramePreview) }

    assert_selector "main#main"
  end
end
