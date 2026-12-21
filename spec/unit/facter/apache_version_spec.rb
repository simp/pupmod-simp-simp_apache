# frozen_string_literal: true

require 'spec_helper'

describe 'apache_version' do
  before(:each) do
    Facter.clear
    allow(Facter::Core::Execution).to receive(:which).and_call_original
    allow(Facter::Core::Execution).to receive(:execute).and_call_original
  end

  after(:each) { Facter.clear }

  context 'when httpd is not installed' do
    before(:each) do
      allow(Facter::Core::Execution).to receive(:which).with('httpd').and_return(nil)
    end

    it 'is not resolved' do
      expect(Facter.fact(:apache_version).value).to be_nil
    end
  end

  context 'when httpd is installed' do
    before(:each) do
      allow(Facter::Core::Execution).to receive(:which).with('httpd').and_return('/usr/sbin/httpd')
    end

    it 'does not run apachectl' do
      allow(Facter::Core::Execution).to receive(:execute).with('/usr/sbin/httpd -v', on_fail: nil).and_return('')
      expect(Facter::Core::Execution).not_to receive(:execute).with(%r{apachectl}, anything)
      Facter.fact(:apache_version).value
    end

    it 'returns the version reported by httpd -v' do
      allow(Facter::Core::Execution).to receive(:execute).with('/usr/sbin/httpd -v', on_fail: nil).and_return(
        "Server version: Apache/2.4.37 (Red Hat Enterprise Linux)\nServer built:   Nov 12 2024 00:00:00\n",
      )
      expect(Facter.fact(:apache_version).value).to eq('2.4.37')
    end

    it "returns 'unknown' when httpd -v fails" do
      allow(Facter::Core::Execution).to receive(:execute).with('/usr/sbin/httpd -v', on_fail: nil).and_return(nil)
      expect(Facter.fact(:apache_version).value).to eq('unknown')
    end

    it "returns 'unknown' when the output has no version" do
      allow(Facter::Core::Execution).to receive(:execute).with('/usr/sbin/httpd -v', on_fail: nil).and_return('garbage')
      expect(Facter.fact(:apache_version).value).to eq('unknown')
    end
  end
end
