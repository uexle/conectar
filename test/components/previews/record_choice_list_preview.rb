class RecordChoiceListPreview < ViewComponent::Preview
  def linked
    render RecordChoiceList.new(choices: [ { label: "Acme", path: "#" } ], project: nil, target: nil)
  end

  def empty
    render RecordChoiceList.new(choices: [], project: nil, target: nil)
  end
end
