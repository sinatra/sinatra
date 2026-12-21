# frozen_string_literal: true

RSpec.describe Rack::Protection::IPSpoofing do
  it_behaves_like 'any rack application'

  it 'accepts requests without X-Forward-For header' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.4', 'HTTP_X_REAL_IP' => '4.3.2.1')
    expect(last_response).to be_ok
  end

  it 'accepts requests with proper X-Forward-For header' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.4',
                 'HTTP_X_FORWARDED_FOR' => '192.168.1.20, 1.2.3.4, 127.0.0.1')
    expect(last_response).to be_ok
  end

  it 'denies requests where the client spoofs X-Forward-For but not the IP' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.4', 'HTTP_X_FORWARDED_FOR' => '1.2.3.5')
    expect(last_response).not_to be_ok
  end

  it 'denies requests where the client spoofs the IP but not X-Forward-For' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.5',
                 'HTTP_X_FORWARDED_FOR' => '192.168.1.20, 1.2.3.4, 127.0.0.1')
    expect(last_response).not_to be_ok
  end

  it 'denies requests where IP and X-Forward-For are spoofed but not X-Real-IP' do
    get('/', {},
        'HTTP_CLIENT_IP' => '1.2.3.5',
        'HTTP_X_FORWARDED_FOR' => '1.2.3.5',
        'HTTP_X_REAL_IP' => '1.2.3.4')
    expect(last_response).not_to be_ok
  end

  it 'accepts requests with a matching Forwarded header' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.4',
                 'HTTP_FORWARDED' => 'for=192.168.1.20;for=1.2.3.4;for=127.0.0.1')
    expect(last_response).to be_ok
  end

  it 'denies requests where the client spoofs Forwarded but not the IP' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.5', 'HTTP_FORWARDED' => 'for=1.2.3.4')
    expect(last_response).not_to be_ok
  end

  it 'accepts Forwarded IPv6 entries with a port' do
    get('/', {}, 'HTTP_X_REAL_IP' => '2001:db8:cafe::17',
                 'HTTP_FORWARDED' => 'for=1.2.3.4, for="[2001:db8:cafe::17]:4711"')
    expect(last_response).to be_ok
  end

  it 'prefers Forwarded over X-Forwarded-For by default' do
    get('/', {}, 'HTTP_CLIENT_IP' => '1.2.3.4',
                 'HTTP_FORWARDED' => 'for=1.2.3.4', 'HTTP_X_FORWARDED_FOR' => '1.2.3.5')
    expect(last_response).to be_ok
  end
end
