module Gallery
  class FolderForCommand
    class << self
      def call(owner)
        new(owner).call
      end
    end

    def initialize(owner)
      @owner = owner
    end

    def call
      owner.gallery_folder || create_folder
    end

    private

    attr_reader :owner

    def tenant
      owner.tenant
    end

    def root_key
      owner.class::GALLERY_ROOT_KEY
    end

    def create_folder
      parent = root
      Folder.transaction(requires_new: true) { owner.create_gallery_folder!(tenant:, parent:, name: owner.gallery_folder_name) }
    rescue ActiveRecord::RecordNotUnique
      owner.reload_gallery_folder
    end

    def root
      Folder.transaction(requires_new: true) do
        tenant.gallery_folders.find_or_create_by!(key: root_key) { |folder| folder.name = I18n.t("gallery.roots.#{root_key}") }
      end
    rescue ActiveRecord::RecordNotUnique
      tenant.gallery_folders.find_by!(key: root_key)
    end
  end
end
