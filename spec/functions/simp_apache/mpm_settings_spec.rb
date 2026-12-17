require 'spec_helper'

describe 'simp_apache::mpm_settings' do
  it 'returns nothing when nothing is set' do
    is_expected.to run.with_params('event', { 'ServerLimit' => nil, 'MaxRequestWorkers' => nil }).and_return({})
  end

  it 'leaves the limits alone when the defaults are enough' do
    is_expected.to run.with_params('worker', { 'ThreadsPerChild' => 25, 'MaxClients' => 400 })
                      .and_return({ 'ThreadsPerChild' => 25, 'MaxClients' => 400 })
    is_expected.to run.with_params('prefork', { 'ServerLimit' => nil, 'MaxClients' => 256 })
                      .and_return({ 'MaxClients' => 256 })
  end

  context 'with the prefork MPM' do
    it 'sets ServerLimit to MaxClients when that is more than 256' do
      is_expected.to run.with_params('prefork', { 'ServerLimit' => nil, 'StartServers' => 8, 'MaxClients' => 3000 })
                        .and_return({ 'ServerLimit' => 3000, 'StartServers' => 8, 'MaxClients' => 3000 })
    end

    it 'keeps a ServerLimit lower than MaxClients, with a warning' do
      expect(Puppet::Util::Log).to receive(:create).with(hash_including(level: :warning, message: %r{prefork MPM's ServerLimit of 300 is too low for its other settings, which need 3000}))
      is_expected.to run.with_params('prefork', { 'ServerLimit' => 300, 'MaxClients' => 3000 })
                        .and_return({ 'ServerLimit' => 300, 'MaxClients' => 3000 })
    end
  end

  ['worker', 'event'].each do |mpm|
    context "with the #{mpm} MPM" do
      let(:workers) { (mpm == 'worker') ? 'MaxClients' : 'MaxRequestWorkers' }

      it 'sets ServerLimit to the servers needed, using the default of 25 threads per child' do
        is_expected.to run.with_params(mpm, { 'ServerLimit' => nil, workers => 3000 })
                          .and_return({ 'ServerLimit' => 120, workers => 3000 })
      end

      it 'rounds the servers needed up' do
        is_expected.to run.with_params(mpm, { 'ThreadsPerChild' => 30, workers => 1000 })
                          .and_return({ 'ServerLimit' => 34, 'ThreadsPerChild' => 30, workers => 1000 })
      end

      it 'sets ThreadLimit to ThreadsPerChild when that is more than 64' do
        is_expected.to run.with_params(mpm, { 'ThreadLimit' => nil, 'ThreadsPerChild' => 100, workers => 1000 })
                          .and_return({ 'ThreadLimit' => 100, 'ThreadsPerChild' => 100, workers => 1000 })
      end

      it 'keeps limits that are high enough' do
        is_expected.to run.with_params(mpm, { 'ServerLimit' => 200, 'ThreadLimit' => 128, 'ThreadsPerChild' => 100, workers => 10_000 })
                          .and_return({ 'ServerLimit' => 200, 'ThreadLimit' => 128, 'ThreadsPerChild' => 100, workers => 10_000 })
      end

      it 'keeps a ServerLimit that is too low, with a warning' do
        expect(Puppet::Util::Log).to receive(:create).with(hash_including(level: :warning, message: %r{#{mpm} MPM's ServerLimit of 16 is too low for its other settings, which need 120}))
        is_expected.to run.with_params(mpm, { 'ServerLimit' => 16, workers => 3000 })
                          .and_return({ 'ServerLimit' => 16, workers => 3000 })
      end

      it 'keeps a ThreadLimit that is too low, with a warning' do
        expect(Puppet::Util::Log).to receive(:create).with(hash_including(level: :warning, message: %r{#{mpm} MPM's ThreadLimit of 64 is too low for its other settings, which need 100}))
        is_expected.to run.with_params(mpm, { 'ThreadLimit' => 64, 'ThreadsPerChild' => 100 })
                          .and_return({ 'ThreadLimit' => 64, 'ThreadsPerChild' => 100 })
      end

      it 'does not divide by a ThreadsPerChild of 0' do
        is_expected.to run.with_params(mpm, { 'ThreadsPerChild' => 0, workers => 10 })
                          .and_return({ 'ThreadsPerChild' => 0, workers => 10 })
      end
    end
  end
end
