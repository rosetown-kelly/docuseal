# frozen_string_literal: true

describe SendSubmitterInvitationSmsJob do
  let(:author) { create(:user) }
  let(:template) { create(:template, account: author.account, author:, attachment_count: 0) }
  let(:submission) { create(:submission, :with_submitters, template:, created_by_user: author) }
  let(:submitter) { submission.submitters.first }

  before do
    submitter.update!(phone: '+15555550123', email: nil, preferences: { 'send_sms' => true, 'send_email' => false })
    allow(TwilioSms).to receive(:deliver).and_return('sid' => 'SMtest', 'status' => 'queued', 'num_segments' => '1')
  end

  it 'enqueues and delivers a tracked invitation to a phone-only recipient' do
    Submitters.send_signature_requests([submitter])

    expect(described_class.jobs.pluck('args')).to eq([[{ 'submitter_id' => submitter.id }]])
    expect(SendSubmitterInvitationEmailJob.jobs).to be_empty

    described_class.new.perform('submitter_id' => submitter.id)

    token = SubmissionEvents.build_tracking_param(submitter, 'click_sms')
    link = "/s/#{submitter.slug}?c=#{token}"
    expect(TwilioSms).to have_received(:deliver).with(to: submitter.phone, body: include(link))
    expect(submitter.reload.sent_at).to be_present
    expect(submitter.submission_events.find_by!(event_type: 'send_sms').data).to include('twilio_sid' => 'SMtest')
  end

  it 'preserves scheduled invitation delays' do
    freeze_time do
      Submitters.send_signature_requests([submitter], delay_seconds: 30)

      expect(described_class.jobs.first['at']).to eq(30.seconds.from_now.to_f)
    end
  end

  it 'does not enqueue declined recipients or recipients who have SMS disabled' do
    submitter.update!(declined_at: Time.current)
    Submitters.send_signature_requests([submitter])
    submitter.update!(declined_at: nil, preferences: { 'send_sms' => false, 'send_email' => false })
    Submitters.send_signature_requests([submitter])

    expect(described_class.jobs).to be_empty
  end

  it 'does not deliver invitations for expired submissions' do
    submission.update!(expire_at: 1.minute.ago)
    described_class.new.perform('submitter_id' => submitter.id)

    expect(TwilioSms).not_to have_received(:deliver)
    expect(submitter.reload.sent_at).to be_nil
  end

  it 'does not record a successful send when Twilio rejects delivery' do
    allow(TwilioSms).to receive(:deliver).and_raise(TwilioSms::DeliveryError, 'Rejected')

    expect do
      described_class.new.perform('submitter_id' => submitter.id)
    end.to raise_error(TwilioSms::DeliveryError)

    expect(submitter.reload.sent_at).to be_nil
    expect(submitter.submission_events.where(event_type: 'send_sms')).to be_empty
  end
end
