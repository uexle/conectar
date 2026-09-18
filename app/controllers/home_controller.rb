class HomeController < ApplicationController
  allow_unauthenticated_access
  layout "portal"

  def show
  end
end
