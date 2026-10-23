module Ui
  # The server side of the Combobox preview: answers `src:` with the options that match `q`, the way
  # a screen's endpoint does with Ui::Combobox::Option.
  #
  # @hidden
  class ComboboxResultsPreview < ViewComponent::Preview
    PEOPLE = [ [ "Ana Souza", "1" ], [ "Bruno Lima", "2" ], [ "Carla Mendes", "3" ], [ "Daniel Ávila", "4" ], [ "Elisa Prado", "5" ], [ "Fábio Nunes", "6" ] ].freeze

    # Lookbook hands the query string to the example through its @param tags; it drops the array
    # form (exclude_ids[]), so the preview does not exclude, and the controller hides the chosen ones.
    #
    # @param q text
    def results(q: "")
      needle = I18n.transliterate(q.to_s).downcase
      people = PEOPLE.select { |name, _| I18n.transliterate(name).downcase.include?(needle) }
      render_with_template(template: "ui/combobox_results_preview/results", locals: { people: })
    end
  end
end
