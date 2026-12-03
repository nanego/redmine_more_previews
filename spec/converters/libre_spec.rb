# frozen_string_literal: true

require "spec_helper"
require File.expand_path("../support/more_previews_helpers", __dir__)

describe "Libre converter" do
  include MorePreviewsHelpers

  fixtures :projects, :users, :issues, :trackers, :issue_statuses, :enumerations

  before { enable_libre_odt_converter }

  around { |example| with_tmp_attachments_directory(&example) }

  let(:server_image) { Rails.root.join("test/fixtures/files/2010/11/101123161450_testfile_1.png") }

  # Flat ODF text document showing an image linked to a file of the server
  let(:document) do
    <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <office:document xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
        xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
        xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
        xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
        xmlns:xlink="http://www.w3.org/1999/xlink"
        office:version="1.3" office:mimetype="application/vnd.oasis.opendocument.text">
        <office:body><office:text>
          <text:p>Linked image</text:p>
          <text:p><draw:frame draw:name="image" svg:width="2cm" svg:height="2cm">
            <draw:image xlink:href="file://#{server_image}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/>
          </draw:frame></text:p>
        </office:text></office:body>
      </office:document>
    XML
  end

  def pdf_preview
    attachment = create_attachment("linked_image.odt", document)
    pdf = nil
    attachment.more_preview(format: "pdf") { |data| pdf = data }
    pdf.to_s
  end

  it "blocks linked content in the LibreOffice profile used for the conversion" do
    profile = nil
    allow_any_instance_of(Libre).to receive(:command) do |_conversion, cmd|
      user_installation = cmd[%r{-env:UserInstallation=file://(\S+)}, 1]
      profile = File.read(File.join(user_installation, "user", "registrymodifications.xcu"))
    end

    pdf_preview

    expect(profile).to include('<prop oor:name="BlockUntrustedRefererLinks" oor:op="fuse"><value>true</value></prop>')
  end

  it "does not embed a server image linked by the document" do
    skip "LibreOffice is not installed" unless system("soffice --version", out: File::NULL, err: File::NULL)

    pdf = pdf_preview

    expect(pdf).to start_with("%PDF")
    expect(pdf).not_to match(%r{/Subtype\s*/Image})
  end
end
