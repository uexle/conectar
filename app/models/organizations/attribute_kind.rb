# O que um tipo de atributo significa: coluna, literal de padrão, conversão do formulário e do JSON,
# serialização, listagem e exibição em texto puro. Uma subclasse por tipo em `attribute_kind/`; a
# lista abaixo é o registro (explícita: com `eager_load` desligado, subclasse não carregada sumiria).
# Regras e a coluna `kind` seguem com o nome (string); quem precisa do tipo chama `fetch`. O tipo
# não gera HTML: os helpers perguntam e desenham. Dentro deste namespace `Integer`, `Date` e `File`
# são tipos do registro; o core vai com `::`.
class Organizations::AttributeKind
  def self.all
    @all ||= [ Text, Integer, Decimal, Boolean, Date, Datetime, Enumeration, File, Relation ].map(&:new).freeze
  end

  def self.names = all.map(&:name)

  # Aceita string ou símbolo; nome desconhecido levanta `KeyError`.
  def self.fetch(name)
    @by_name ||= all.index_by(&:name).freeze
    @by_name.fetch(name.to_s)
  end

  def name = self.class.name.demodulize.underscore

  # Tipo da coluna física; `nil` quando o valor não mora numa coluna (arquivo).
  def column_type = nil

  def scalar? = true
  def accepts_default? = false
  # Pode dar nome ao registro (campo de exibição do modelo).
  def display_field? = false
  # `''` conta como vazio (obrigatório, único) e o tipo entra na busca textual.
  def blank_string? = false
  # O obrigatório verifica vazio; falso quando o próprio valor nunca é vazio (`false` é um valor).
  def presence_checked? = true

  def relation? = false
  def file? = false
  def enumeration? = false

  # Valor de padrão ou de preenchimento, já sem espaços nas pontas.
  def literal_valid?(_value, enum_values: []) = true

  # Erro do valor bruto do formulário (`read_attribute_before_type_cast`): símbolo ou `nil`.
  def form_error(_raw, enum_values: []) = nil

  # Valor do corpo JSON já convertido, ou o símbolo do erro. `nil` e `""` opcional viram `nil`;
  # `""` obrigatório passa para a validação do obrigatório.
  def cast_json(value, required: false)
    return if value.nil? || (value == "" && !required)
    return value if value == ""

    cast_json_value(value)
  rescue ArgumentError, TypeError
    :invalid
  end

  # O fragmento `{ chave => valor }` do registro no corpo JSON.
  def serialize(record, rule, url_options: {})
    { rule[:identifier] => serialize_value(record.read_attribute(rule[:column])) }
  end

  # Busca por número exato na listagem.
  def exact_match? = false

  # Valores do filtro da listagem, ou `nil` quando o tipo não filtra.
  def filter_values(enum_values: []) = nil

  # Rótulo de um valor do filtro (vem como string do pedido).
  def filter_label(value) = value.to_s

  def empty_value?(value) = value.nil?

  # Texto puro para exibir um valor não vazio.
  def format(value) = value

  # Método do form builder e opções próprias do tipo.
  def input_field = :text_field
  def input_options = {}

  # Célula da listagem: alinhada como número, ou com quebra de texto longo.
  def numeric? = false
  def wraps? = false

  # Na listagem o valor sai pelo rótulo do catálogo (`listings.catalogs…`), como `true`/`false`.
  def catalog_labeled? = false

  private
  def cast_json_value(value) = value

  def serialize_value(value) = value
end
