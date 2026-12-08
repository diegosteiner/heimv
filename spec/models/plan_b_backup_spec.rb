# frozen_string_literal: true

# == Schema Information
#
# Table name: plan_b_backups
#
#  id              :bigint           not null, primary key
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  organisation_id :bigint           not null
#

require 'rails_helper'

RSpec.describe PlanBBackup do
  subject(:plan_b_backup) { create(:plan_b_backup, organisation:) }

  let(:organisation) { create(:organisation) }
  let!(:booking) do
    create(:booking, organisation:, begins_at: 1.week.from_now.change(hour: 9))
  end

  let(:csv_files) do
    files = []
    Zip::File.open_buffer(plan_b_backup.zip.download) do |zip|
      zip.each do |entry|
        content = entry.get_input_stream.read.force_encoding('UTF-8').delete_prefix("\uFEFF")
        files << CSV.parse(content, col_sep: ';')
      end
    end
    files
  end

  it 'contains three csv files' do
    expect(csv_files.size).to eq(3)
  end

  it 'exports the bookings' do
    bookings_csv = csv_files.first
    expect(bookings_csv.drop(1).map(&:first)).to include(booking.id)
  end

  it 'exports the tenants' do
    tenants_csv = csv_files.second
    expect(tenants_csv.drop(1).map(&:first)).to include(booking.tenant.id.to_s)
  end
end
