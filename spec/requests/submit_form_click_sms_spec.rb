# frozen_string_literal: true

describe 'SMS invitation tracking' do
  let(:author) { create(:user) }
  let(:template) { create(:template, account: author.account, author:, attachment_count: 0) }
  let(:submission) { create(:submission, :with_submitters, template:, created_by_user: author) }
  let(:submitter) { submission.submitters.first }

  it 'records a valid SMS link click without requiring a login' do
    token = SubmissionEvents.build_tracking_param(submitter, 'click_sms')

    expect do
      post "/s/#{submitter.slug}/click_sms", params: { c: token }, as: :json
    end.to change { submitter.submission_events.where(event_type: 'click_sms').count }.by(1)

    expect(response).to have_http_status(:ok)
  end

  it 'ignores missing or invalid tracking tokens' do
    expect do
      post "/s/#{submitter.slug}/click_sms", as: :json
      post "/s/#{submitter.slug}/click_sms", params: { c: 'invalid' }, as: :json
    end.not_to(change { submitter.submission_events.where(event_type: 'click_sms').count })

    expect(response).to have_http_status(:ok)
  end

  it 'does not accept an email tracking token as an SMS click' do
    token = SubmissionEvents.build_tracking_param(submitter, 'click_email')

    expect do
      post "/s/#{submitter.slug}/click_sms", params: { c: token }, as: :json
    end.not_to(change { submitter.submission_events.where(event_type: 'click_sms').count })
  end

  it 'keeps the previous SMS tracking endpoint working' do
    token = SubmissionEvents.build_tracking_param(submitter, 'click_sms')

    expect do
      post '/api/submitter_sms_clicks', params: { submitter_slug: submitter.slug, c: token }, as: :json
    end.to change { submitter.submission_events.where(event_type: 'click_sms').count }.by(1)

    expect(response).to have_http_status(:ok)
  end
end
