module Select2Helpers
  SELECT2_GEOMETRY = <<~JS.freeze
    (() => {
      const dropdown = document.querySelector('.select2-dropdown--open');
      const list = dropdown.getBoundingClientRect();
      const field = dropdown.closest('.select2-wrapper').querySelector('.select2-trigger').getBoundingClientRect();
      const inset = 12;
      const corners = [[list.left + inset, list.top + inset], [list.right - inset, list.bottom - inset]];

      return {
        below: list.top >= field.bottom,
        inside_screen: list.left >= 0 && list.right <= window.innerWidth && list.bottom <= window.innerHeight,
        uncovered: corners.every(([x, y]) => dropdown.contains(document.elementFromPoint(x, y))),
      };
    })()
  JS

  def expect_select2_over_modal(selector)
    find("#{selector} .select2-trigger").click
    expect(page).to have_css("#{selector} .select2-dropdown--open")
    expect(page.evaluate_script(SELECT2_GEOMETRY)).to eq('below' => true, 'inside_screen' => true, 'uncovered' => true)
  end
end

RSpec.configure do |config|
  config.include Select2Helpers, type: :feature
end
