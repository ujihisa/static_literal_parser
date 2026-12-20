# frozen_string_literal: true

require 'test/unit'
require 'static_literal_parser'

ToplevelConstant = Object.new

module TestingModule
  class YoClass
    X = 123
  end
end

class StaticLiteralParserTest < Test::Unit::TestCase
  def test_literals
    assert_equal(1, StaticLiteralParser.parse('1', {}))
    assert_equal(0b010101, StaticLiteralParser.parse('0b010101', {}))
    assert_equal(0o1247123, StaticLiteralParser.parse('0o1247123', {}))
    assert_equal(0x1a3b, StaticLiteralParser.parse('0x1a3b', {}))
    assert_equal(0.23, StaticLiteralParser.parse('0.23', {}))
    assert_equal(1i, StaticLiteralParser.parse('1i', {}))
    assert_equal(2r, StaticLiteralParser.parse('2r', {}))
    assert_equal('hello', StaticLiteralParser.parse('"hello"', {}))
    assert_equal('hello', StaticLiteralParser.parse("'hello'", {}))
    assert_equal(:world, StaticLiteralParser.parse(':world', {}))
    assert_equal(/this/, StaticLiteralParser.parse('/this/', {}))
    assert_equal(nil, StaticLiteralParser.parse('nil', {}))
    assert_equal(true, StaticLiteralParser.parse('true', {}))
    assert_equal(false, StaticLiteralParser.parse('false', {}))
  end

  def test_dynamic_stuff_fails
    assert_raise {
      StaticLiteralParser.parse('"hello #{123}"', {}) # DSTR
    }
    assert_raise {
      StaticLiteralParser.parse('1..3', {}) # DOT2
    }
    assert_raise {
      StaticLiteralParser.parse('/this #{234}/', {}) # DREGX
    }
  end

  def test_array
    assert_equal([], StaticLiteralParser.parse('[]', {}))
    assert_equal([1, 2, 3], StaticLiteralParser.parse('[1, 2, 3]', {}))
    assert_equal([[]], StaticLiteralParser.parse('[[]]', {}))
    assert_equal([1, [2, 3], [], [4]], StaticLiteralParser.parse('[1, [2, 3], [], [4]]', {}))
  end

  def test_constants
    assert_equal(ToplevelConstant, StaticLiteralParser.parse('ToplevelConstant', {ToplevelConstant: ToplevelConstant}))

    x = Object.new
    assert_equal(x, StaticLiteralParser.parse('ToplevelConstant', {ToplevelConstant: x}))

    assert_equal(TestingModule::YoClass::X, StaticLiteralParser.parse('TestingModule::YoClass::X', {
      'TestingModule': TestingModule,
      'TestingModule::YoClass': TestingModule::YoClass,
      'TestingModule::YoClass::X': TestingModule::YoClass::X,
    }))
  end

  def test_falsey_constants
    assert_equal([false, nil], StaticLiteralParser.parse('[FalseConstant, NilConstant]', {
      FalseConstant: false,
      NilConstant: nil,
    }))

    assert_equal([false, nil], StaticLiteralParser.parse('[TestingModule::YoClass::FalseValue, TestingModule::YoClass::NilValue]', {
      'TestingModule': TestingModule,
      'TestingModule::YoClass': TestingModule::YoClass,
      'TestingModule::YoClass::FalseValue': false,
      'TestingModule::YoClass::NilValue': nil,
    }))
  end

  def test_constants_in_array
    assert_equal(ToplevelConstant, StaticLiteralParser.parse('ToplevelConstant', ['ToplevelConstant']))

    assert_equal(
      TestingModule::YoClass::X,
      StaticLiteralParser.parse('TestingModule::YoClass::X', ['TestingModule::YoClass::X']))
  end

  def test_array_constants_keep_ruby_lookup_side_effects_by_default
    missing_constant_calls = []
    constant_owner = Module.new do
      define_singleton_method(:const_missing) {|name|
        missing_constant_calls << name
        :handled
      }
    end
    Object.const_set(:ArrayLookupCompatibility, constant_owner)

    assert_equal(
      :handled,
      StaticLiteralParser.parse('ArrayLookupCompatibility::Missing', ['ArrayLookupCompatibility::Missing']))
    assert_equal([:Missing], missing_constant_calls)
  ensure
    Object.send(:remove_const, :ArrayLookupCompatibility) if Object.const_defined?(:ArrayLookupCompatibility, false)
  end

  def test_defined_only_resolves_defined_top_level_constants
    assert_equal(
      ToplevelConstant,
      StaticLiteralParser.parse('ToplevelConstant', ['ToplevelConstant'], constant_lookup: :defined_only))
  end

  def test_defined_only_resolves_defined_nested_constants
    assert_equal(
      TestingModule::YoClass::X,
      StaticLiteralParser.parse('TestingModule::YoClass::X', ['TestingModule::YoClass::X'], constant_lookup: :defined_only))
  end

  def test_defined_only_rejects_missing_constants_without_calling_const_missing
    const_missing_calls = []
    constant_owner = Module.new do
      define_singleton_method(:const_missing) {|name|
        const_missing_calls << name
        :handled
      }
    end
    Object.const_set(:DefinedOnlyMissingCompatibility, constant_owner)

    assert_raise(NameError) do
      StaticLiteralParser.parse(
        'DefinedOnlyMissingCompatibility::Missing',
        ['DefinedOnlyMissingCompatibility::Missing'],
        constant_lookup: :defined_only)
    end
    assert_equal([], const_missing_calls)
  ensure
    Object.send(:remove_const, :DefinedOnlyMissingCompatibility) if Object.const_defined?(:DefinedOnlyMissingCompatibility, false)
  end

  def test_defined_only_rejects_autoloaded_constants_without_loading_them
    constant_owner = Module.new
    autoload_path = '/path/that/does/not/exist/static_literal_parser_autoloaded'
    constant_owner.autoload(:Autoloaded, autoload_path)
    Object.const_set(:DefinedOnlyAutoloadCompatibility, constant_owner)

    assert_raise(NameError) do
      StaticLiteralParser.parse(
        'DefinedOnlyAutoloadCompatibility::Autoloaded',
        ['DefinedOnlyAutoloadCompatibility::Autoloaded'],
        constant_lookup: :defined_only)
    end
    assert_equal(autoload_path, constant_owner.autoload?(:Autoloaded, false))
  ensure
    Object.send(:remove_const, :DefinedOnlyAutoloadCompatibility) if Object.const_defined?(:DefinedOnlyAutoloadCompatibility, false)
  end

  def test_defined_only_keeps_hash_constant_lookup_explicit
    assert_equal(
      :provided_value,
      StaticLiteralParser.parse('UnrelatedConstant', {UnrelatedConstant: :provided_value}, constant_lookup: :defined_only))
  end

  def test_unknown_constant_lookup_mode_is_rejected
    assert_raise(ArgumentError) do
      StaticLiteralParser.parse('ToplevelConstant', ['ToplevelConstant'], constant_lookup: :unknown)
    end
  end

  def test_hash
    assert_equal({a: 1}, StaticLiteralParser.parse('{a: 1}', {}))
    assert_equal({}, StaticLiteralParser.parse('{}', {}))
    assert_equal([{}], StaticLiteralParser.parse('[{}]', {}))
  end
end
