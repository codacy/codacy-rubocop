# frozen_string_literal: true

require 'rubocop'

# Lint without the gems a repository's config needs but the image doesn't ship, instead of failing the whole run.
module LintWithoutMissingGems
  def self.skip(name)
    # The config's cops from a skipped gem are unknown to RuboCop
    RuboCop::ConfigLoader.ignore_unrecognized_cops = true
    @skipped ||= {}
    return if @skipped[name]

    @skipped[name] = true
    warn "codacy-rubocop: gem \"#{name}\" is not available, linting without it"
  end

  def self.installed?(name)
    Gem::Specification.find_all_by_name(name).any?
  end

  module ConfigLoaderResolver
    def resolve_plugins(rubocop_config, plugins)
      Array(plugins).flat_map do |plugin|
        Array(super(rubocop_config, [plugin]))
      rescue RuboCop::Plugin::LoadError
        name = plugin.is_a?(Hash) ? plugin.keys.first : plugin
        raise if LintWithoutMissingGems.installed?(name)

        LintWithoutMissingGems.skip(name)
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
    rescue ::LoadError => e
      missing = e.path || e.message[/cannot load such file -- (\S+)/, 1]
      raise if feature.start_with?('.') || ![feature, feature.tr('-', '/')].include?(missing)

      LintWithoutMissingGems.skip(feature)
    end
  end
end

RuboCop::ConfigLoaderResolver.prepend(LintWithoutMissingGems::ConfigLoaderResolver)
RuboCop::FeatureLoader.singleton_class.prepend(LintWithoutMissingGems::FeatureLoader)
