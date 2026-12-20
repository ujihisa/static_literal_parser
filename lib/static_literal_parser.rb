# frozen_string_literal: true

module StaticLiteralParser
  def self.parse(str, constants, constant_lookup: :ruby)
    unless [:ruby, :defined_only].include?(constant_lookup)
      raise ArgumentError, "Unsupported constant lookup mode: #{constant_lookup}"
    end

    case constants
    when Array
      parse(str, constant_strs_array_to_hash(constants, constant_lookup: constant_lookup))
    when Hash
      parse_(RubyVM::AbstractSyntaxTree.parse(str), constants)
    else
      raise ArgumentError, "Unsupported constants type: #{constants}"
    end
  end

  private_class_method def self.parse_(node, constants)
    return unless node
    case node.type
    when :SCOPE
      parse_(node.children[2], constants)
    when :LIST, :ZLIST, :ZARRAY, :ARRAY
      node.children[0..-2].map {|x| parse_(x, constants) }
    when :HASH
      Hash[*parse_(node.children[0], constants)]
    when :LIT # Old name for Ruby 3.3 or older. As well as STR and NIL
      node.children[0]
    when :INTEGER, :FLOAT, :SYM, :IMAGINARY, :RATIONAL, :STR, :REGX, :NIL
      node.children[0]
    when :TRUE
      true
    when :FALSE
      false
    when :CONST
      constants.fetch(node.children[0]) { raise "Missing const: #{node.children[0]}" }
    when :COLON2
      (parent, child) = node.children
      case parent.type
      when :CONST, :COLON2
        parent = parse_(parent, constants)
        name = :"#{parent}::#{child}"
        constants.fetch(name) { raise "Missing nested const: #{[parent, child]}" }
      else
        raise "Unexpected COLON2 parent #{parent.type}"
      end
    when :DSTR, :DOT2, :DREGX
      raise "Unsupported node: #{node.type}\nStaticLiteralParser does not support any dynamic evaluations."
    else
      raise "Unexpected node #{node.type}"
    end
  end

  private_class_method def self.constant_strs_array_to_hash(constant_strs_array, constant_lookup:)
    constant_strs_array.flat_map {|constant|
      constant.split('::').inject([]) {|memo, part|
        [*memo, [memo.last, part].compact.join('::')]
      }
    }.to_h {|name|
      c = case constant_lookup
      when :ruby
        Object.const_get(name)
      when :defined_only
        constant_get_defined_only(name)
      end
      [name.to_sym, c]
    }
  end

  private_class_method def self.constant_get_defined_only(name)
    parts = name.split('::')
    owner = Object
    value = nil

    parts.each do |part|
      unless owner.is_a?(Module)
        raise NameError, "Not a module or class while looking up constant: #{name}"
      end
      if owner.autoload?(part, false)
        raise NameError, "Autoloaded constant: #{name}"
      end
      unless owner.const_defined?(part, false)
        raise NameError, "Missing const: #{name}"
      end

      value = owner.const_get(part, false)
      owner = value
    end

    value
  end
end
