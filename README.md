# Static Literal Parser for Ruby

```ruby
# data.txt
{
  name: 'ujihisa',
  tags: ['ruby', 'vim'],
  country: CANADA,
  money: 10.02,
}

# main_code.rb
require 'static_literal_parser'
CANADA = ...

pp StaticLiteralParser.parse(
  File.read('/tmp/data.txt'),
  {CANADA: CANADA})
#=> {:name=>"ujihisa", :tags=>["ruby", "vim"], :country=>..., :money=>10.02}
```

StaticLiteralParser parses supported Ruby literal syntax into Ruby objects without evaluating the source string. It uses `RubyVM::AbstractSyntaxTree` to parse the source and construct the result.

## Security considerations

This library is not a sandbox. It sets no input-size or nesting limits, so applications that parse untrusted or large strings should enforce resource limits themselves. When `constants` is an Array, names are resolved with `Object.const_get`; normal Ruby constant lookup may trigger autoloading or `const_missing`. Use the Array form only when those effects are acceptable.

* This does not depend on any other libraries
* This uses CRuby's `RubyVM::AbstractSyntaxTree` class
    * This may not work with other Ruby implementations
* Requires CRuby 2.6.6 or later

## API

* `StaticLiteralParser.parse(str, constants, constant_lookup: :ruby)`
    * `constant_lookup:` is optional and defaults to `:ruby` so existing two-argument calls remain valid and keep their current behaviour.
    * Pass a String that can be parsed as Ruby code into str arg. Note that it
      won't even try to execute anything, any dynamic things will end up raising
      RuntimeError, such as "#{1 + 2}"
    * Pass a Hash to constants arg. This hash is only used as constants to
      lookup in the given str. Note that you must provide all the levels of
      nested constants that you'd like to parse.
    * Pass an Array of constant names to resolve them using Ruby's normal constant lookup. This may trigger autoloading or `const_missing`, as described above.
    * Set `constant_lookup: :defined_only` with an Array to resolve only constants that are directly defined on each `Module` or `Class` in the path. Missing or autoloaded constants raise `NameError` without invoking `const_missing` or loading the autoload target. Hash constants continue to use the supplied map.

### Array constant lookup modes

The default `:ruby` mode keeps Ruby's normal constant lookup:

```ruby
module StaticLiteralParserLookupExample
  Defined = :value

  def self.const_missing(name)
    :"handled_#{name}"
  end
end

StaticLiteralParser.parse(
  'StaticLiteralParserLookupExample::Defined',
  ['StaticLiteralParserLookupExample::Defined'])
#=> :value

StaticLiteralParser.parse(
  'StaticLiteralParserLookupExample::Missing',
  ['StaticLiteralParserLookupExample::Missing'])
#=> :handled_Missing
```

Opt in to `:defined_only` when lookup must avoid autoloading and `const_missing`:

```ruby
StaticLiteralParser.parse(
  'StaticLiteralParserLookupExample::Defined',
  ['StaticLiteralParserLookupExample::Defined'],
  constant_lookup: :defined_only)
#=> :value

StaticLiteralParser.parse(
  'StaticLiteralParserLookupExample::Missing',
  ['StaticLiteralParserLookupExample::Missing'],
  constant_lookup: :defined_only)
# raises NameError without calling const_missing
```

The `:defined_only` mode also rejects autoloaded constants before loading their target. It checks each path segment directly on its owning `Module` or `Class`; inherited constants are not considered defined there. Existing calls keep the default `:ruby` mode.

## FAQ

* Q. Why can't local variables, instance variables, or any other variables be passed like constants?
    * A. Simply because the author had not found use cases for that yet. If there are use cases, let's add them.

## Development

```
ruby test/static_literal_parser_test.rb
```

## Author

Tatsuhiro Ujihisa

## Licence

Static Literal Parser is released under the GPLv3 or any later versions.
https://www.gnu.org/licenses/gpl-3.0.en.html

## Changelog

### 1.3.2 (2026-11-11)

* Correctly resolve top-level and nested constants whose supplied values are `false` or `nil`

### 1.3.1 (2025-04-14)

* Support Ruby 3.4+ which uses Prism internally
* Keep compatibility with older Ruby versions

### 1.3.0 (2025-04-14)

* Add support for Ruby 3.4+ which uses Prism internally

### 1.2.0

* Support constants in Array as an alternative representation

### 1.1.1

* Support `nil`

### 1.1.0

* Support Ruby 2.6.6 or any later versions

### 1.0.0

* Initial release
