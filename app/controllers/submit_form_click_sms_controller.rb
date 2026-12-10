# frozen_string_literal: true

class SubmitFormClickSmsController < ActionController::API
  def create
    @submitter = Submitter.find_by!(slug: params[:submit_form_slug])

    if params[:c].present? && params[:c] == SubmissionEvents.build_tracking_param(@submitter, 'click_sms')
      SubmissionEvents.create_with_tracking_data(@submitter, 'click_sms', request)
    end

    render json: {}
  end
end
