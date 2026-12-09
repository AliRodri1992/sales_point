# frozen_string_literal: true

class DemoRequestPolicy < ApplicationPolicy
  def index?
    DemoRequests::Access.allowed?(user)
  end

  def show?
    index?
  end

  def update?
    index?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      return scope.none unless DemoRequests::Access.allowed?(user)

      scope
    end
  end
end
