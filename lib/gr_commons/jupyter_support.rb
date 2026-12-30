# frozen_string_literal: true

module GRCommons
  # Jupyter Notebook and JupyterLab output.
  module JupyterSupport
    # Sets the environment variable when the module is extended.
    def self.extended(_obj)
      require 'tmpdir'
      ENV['GKS_WSTYPE'] = 'svg'
      ENV['GKS_FILEPATH'] = Dir::Tmpname.create(['plot-', '.svg']) {}
    end

    # Display your plot in Jupyter Notebook / Lab
    def show(display = true)
      emergencyclosegks
      sleep 0.5
      type = ENV['GKS_WSTYPE']
      extension, mime = case type
                        when 'svg', '382' then ['svg', 'image/svg+xml']
                        when 'png', '322', '140' then ['png', 'image/png']
                        when 'jpg', 'jpeg', '321', '144' then ['jpg', 'image/jpeg']
                        when 'gif', '130' then ['gif', 'image/gif']
                        when 'webm', 'ogg', 'mp4', 'mov' then [type, nil]
                        end
      filename = ENV['GKS_FILEPATH']
      return unless extension && filename

      # GKS replaces everything from the last dot in the configured path.
      path = "#{filename.sub(/\.[^.]*\z/, '')}.#{extension}"
      return unless File.file?(path)

      if mime
        data = File.binread(path)
        data.force_encoding(Encoding::UTF_8) if extension == 'svg'
        IRuby.display(data, mime: mime) if display
      else
        require 'base64'
        mimespec = if type == 'mov'
                     'video/quicktime'
                   else
                     "video/#{type}"
                   end
        data = File.binread(path)
        if display
          IRuby.display(
            "<video autoplay controls><source type=\"#{mimespec}\" " \
            "src=\"data:#{mimespec};base64,#{Base64.strict_encode64(data)}\">" \
            '</video>',
            mime: 'text/html'
          )
        end
      end
      data unless display
    end
  end
end
