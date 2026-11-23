# The public API guide (/docs, /docs/{section}): the Começo and Registros sections over a fictional
# project, in the public frame (layouts/public). Unknown sections never reach here (the route lists the eleven).
class DocsController < ApplicationController
  allow_unauthenticated_access
  layout "public"

  def show
    @guide = Api::Guide.new(origin: "https://exemplo.#{request.host}")
    @section = @guide.section(params.fetch(:section, Api::Guide::SECTIONS.first))
  end
end
