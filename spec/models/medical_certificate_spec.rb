require 'rails_helper'

RSpec.describe MedicalCertificate do
  let(:employee) { create(:employee) }

  it 'rejects an employee of another tenant' do
    certificate = build(:medical_certificate, employee:, tenant: create(:tenant))

    expect(certificate).not_to be_valid
    expect(certificate.errors).to be_of_kind(:employee, :other_tenant)
  end

  it 'names its folder without the name of the employee' do
    certificate = create(:medical_certificate, employee:)
    folder = Gallery::FolderForCommand.call(certificate)

    expect(folder).to have_attributes(name: "Atestado #{certificate.id}", path: "atestados/atestado-#{certificate.id}",
                                      tenant: employee.tenant)
  end

  it 'is not removed while it still has files' do
    certificate = create(:medical_certificate, employee:)
    create(:gallery_item, folder: Gallery::FolderForCommand.call(certificate))

    expect(certificate.reload.destroy).to be(false)
    expect(described_class.count).to eq(1)
  end
end
