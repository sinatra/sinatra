require_relative 'test_helper'

MarkdownTest = proc do
  def markdown_app(&block)
    mock_app do
      set :views, __dir__ + '/views'
      get('/', &block)
    end
    get '/'
  end

  def setup
    Tilt.prefer engine, 'markdown', 'mkd', 'md'
    super
  end

  # commonmarker is not installed on all platforms (e.g. jruby)
  def commonmarker_v1_or_higher?
    defined?(CommonMarkerTest) && self.class == CommonMarkerTest && defined?(::Commonmarker)
  end

  # commonmarker 2.9.0 changed how heading anchors are rendered: the anchor now comes
  # after the heading text and uses aria-label/data-heading-content instead of aria-hidden
  def commonmarker_v2_9_or_higher?
    commonmarker_v1_or_higher? && Gem::Version.new(::Commonmarker::VERSION) >= Gem::Version.new('2.9.0')
  end

  # commonmarker 3.0.0 switched to plain CommonMark defaults: the header_ids extension
  # is off, so headings have no id attribute and no anchor link
  def commonmarker_v3_or_higher?
    commonmarker_v1_or_higher? && Gem::Version.new(::Commonmarker::VERSION) >= Gem::Version.new('3.0.0')
  end

  it 'uses the correct engine' do
    assert_equal engine, Tilt[:md]
    assert_equal engine, Tilt[:mkd]
    assert_equal engine, Tilt[:markdown]
  end

  it 'renders inline markdown strings' do
    markdown_app { markdown '# Hiya' }
    assert ok?
    if commonmarker_v3_or_higher?
      assert_equal "<h1>Hiya</h1>\n", body
    elsif commonmarker_v2_9_or_higher?
      assert_equal "<h1 id=\"hiya\">Hiya<a href=\"#hiya\" aria-label=\"Link to heading 'Hiya'\" " \
                   "data-heading-content=\"Hiya\" class=\"anchor\"></a></h1>\n", body
    elsif commonmarker_v1_or_higher?
      assert_equal "<h1><a href=\"#hiya\" aria-hidden=\"true\" class=\"anchor\" id=\"hiya\"></a>Hiya</h1>\n", body
    else
      assert_like "<h1>Hiya</h1>\n", body
    end
  end

  it 'renders .markdown files in views path' do
    markdown_app { markdown :hello }
    assert ok?
    if commonmarker_v3_or_higher?
      assert_equal "<h1>Hello From Markdown</h1>\n", body
    elsif commonmarker_v2_9_or_higher?
      assert_equal "<h1 id=\"hello-from-markdown\">Hello From Markdown<a href=\"#hello-from-markdown\" " \
                   "aria-label=\"Link to heading 'Hello From Markdown'\" " \
                   "data-heading-content=\"Hello From Markdown\" class=\"anchor\"></a></h1>\n", body
    elsif commonmarker_v1_or_higher?
      assert_equal "<h1><a href=\"#hello-from-markdown\" aria-hidden=\"true\" " \
                   "class=\"anchor\" id=\"hello-from-markdown\"></a>Hello From Markdown</h1>\n", body
    else
      assert_like "<h1>Hello From Markdown</h1>", body
    end
  end

  it "raises error if template not found" do
    mock_app { get('/') { markdown :no_such_template } }
    assert_raises(Errno::ENOENT) { get('/') }
  end

  it "renders with inline layouts" do
    mock_app do
      layout { 'THIS. IS. #{yield.upcase}!' }
      get('/') { markdown 'Sparta', :layout_engine => :str }
    end
    get '/'
    assert ok?
    assert_like 'THIS. IS. <P>SPARTA</P>!', body
  end

  it "renders with file layouts" do
    markdown_app {
      markdown 'Hello World', :layout => :layout2, :layout_engine => :erb
    }
    assert ok?
    assert_body "ERB Layout!\n<p>Hello World</p>"
  end

  it "can be used in a nested fashion for partials and whatnot" do
    mock_app do
      template(:inner) { "hi" }
      template(:outer) { "<outer><%= markdown :inner %></outer>" }
      get('/') { erb :outer }
    end

    get '/'
    assert ok?
    assert_like '<outer><p>hi</p></outer>', body
  end
end

[
  "Tilt::PandocTemplate",
  "Tilt::CommonMarkerTemplate",
  "Tilt::KramdownTemplate",
  "Tilt::RedcarpetTemplate",
  "Tilt::RDiscountTemplate"
].each do |template_name|
  begin
    template = Object.const_get(template_name)

    klass = Class.new(Minitest::Test) { define_method(:engine) { template } }
    klass.class_eval(&MarkdownTest)

    name = template_name.split('::').last.sub(/Template$/, 'Test')
    Object.const_set name, klass
  rescue LoadError, NameError
    warn "#{$!}: skipping markdown tests with #{template_name}"
  end
end
