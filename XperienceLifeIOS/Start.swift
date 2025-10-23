//
//  Start.swift
//  XperienceLifeIOS
//
//  Created by Logan O'Roark on 10/21/25.
//

import SwiftUI

struct Start: View {
    var body: some View {
        
            NavigationView{
                
                VStack {
                    
                    Image("XL Logo final")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(-30)
                        .offset(x: 0, y: -200)
                    
                    NavigationLink(destination: Menu()){
                        Text("Start")
                    }
                }
            }
        .padding()
    }
}

#Preview {
    Start()
}

