# The public API guide (/docs, /docs/{section}): the Começo sections over a fictional project, in the
# portal layout. Unknown sections never reach here (the route lists the six).
class DocsController < ApplicationController
  allow_unauthenticated_access
  layout "portal"

  def show
    @guide = ApiGuide.new(origin: "https://exemplo.#{request.host}")
    @section = @guide.section(params.fetch(:section, ApiGuide::SECTIONS.first))
  end
end
