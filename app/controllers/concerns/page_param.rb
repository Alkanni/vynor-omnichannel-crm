# The `page` request parameter of a paginated list: a whole number within PAGES, so the database offset never overflows;
# none is the first page (#412, #413). Include it and add `before_action :validate_page` for the list actions.
module PageParam
  PAGES = 1..10_000

  private

  def validate_page
    page = params[:page]
    return if page.blank? || (page.to_s.match?(/\A\d+\z/) && PAGES.cover?(page.to_i))

    render_could_not_create_error(I18n.t('errors.page.invalid'))
  end
end
