# frozen_string_literal: true

require 'rubocop'

# Lint without the gems a repository's config needs but the image doesn't ship, instead of failing the whole run.
module LintWithoutMissingGems
  def self.skip(name)
    @skipped ||= {}
    return if @skipped[name]

    @skipped[name] = true
    warn "codacy-rubocop: gem \"#{name}\" is not available, linting without it"
  end

  module ConfigLoaderResolver
    def resolve_plugins(rubocop_config, plugins)
      Array(plugins).flat_map do |plugin|
        Array(super(rubocop_config, [plugin]))
      rescue ::LoadError, RuboCop::Plugin::LoadError
        LintWithoutMissingGems.skip(plugin.is_a?(Hash) ? plugin.keys.first : plugin)
        []
      end
    end

    def resolve_inheritance_from_gems(hash)
      gems = hash['inherit_gem']
      gems.select! { |gem_name, _| gem_name == 'rubocop' || gem_available?(gem_name) } if gems.is_a?(Hash)
      super
    end

    private

    def gem_available?(gem_name)
      gem_config_path(gem_name, '')
      true
    rescue Gem::LoadError
      LintWithoutMissingGems.skip(gem_name)
      false
    end
  end

  module FeatureLoader
    def load(config_directory_path:, feature:)
      super
    rescue ::LoadError
      LintWithoutMissingGems.skip(feature)
    end
  end
end

RuboCop::ConfigLoaderResolver.prepend(LintWithoutMissingGems::ConfigLoaderResolver)
RuboCop::FeatureLoader.singleton_class.prepend(LintWithoutMissingGems::FeatureLoader)
